import Foundation
import NigateFSKitCore
import NigateMountIPC

/// 成功文案由展示层填入目标名称，不把提示用的盘号和卷名传给磁盘命令。
struct DeviceActionSuccess {
    let key: String
    var params: [String: String] = [:]
}

@MainActor
struct MountService {
    let backend: NigateMountBackend
    /// 仅报告实际执行阶段。探测、输入和目标复核都不算执行。
    var executionChanged: @MainActor (Bool) -> Void = { _ in }
    var probeFSKit: @MainActor () async -> NigateFSKitControlPlaneState = { await FSKitControlPlaneService.probe() }
    var rejectPassword: () async throws -> Void = { PasswordMemory.forget() }
    var askPassword: (String, [String: String]) async throws -> String

    /// 原生路径没有工具路径、命令参数或密码入口。设备身份由辅助服务独立复核。
    func systemRequest(for action: DeviceAction, device: NTFSDevice) throws -> MountRequest {
        let unsupported = AppError.userMessage(L10n.t("settings.authorization.unsupported"))
        guard backend == .ntfs3gCompatibility, device.devicePath == "/dev/\(device.disk)" else {
            throw unsupported
        }
        let operation: MountRequest.Operation
        switch action {
        case .mount: operation = .mount
        case .unmount: operation = .unmount
        case .restore: operation = .restore
        case .repair, .rename, .format, .eject: throw unsupported
        }
        func identifier(_ value: String?) throws -> UUID? {
            guard let value, !value.isEmpty else { return nil }
            guard let uuid = UUID(uuidString: value) else { throw unsupported }
            return uuid
        }
        let request = try MountRequest(operation: operation, disk: device.disk,
                                       partition: identifier(device.partitionUuid), volume: identifier(device.volumeUuid))
        guard request.valid else { throw unsupported }
        return request
    }

    func confirmSystemResult(_ operation: MountRequest.Operation, device: NTFSDevice) async throws -> DeviceActionSuccess {
        // 系统服务成功返回不等于内核已挂载。FUSE 发布挂载记录可能稍有延迟。
        for attempt in 0..<6 {
            if attempt > 0 { try await Task.sleep(for: .milliseconds(200)) }
            let mounts = try await MountTable.current()
            let rows = MountTable.rows(for: device.devicePath, in: mounts)
            let key: String
            switch operation {
            case .mount:
                guard rows.contains(where: { $0.isFUSE && !$0.isReadOnly }) else { continue }
                key = "messages.mountSuccess"
            case .unmount:
                guard rows.isEmpty else { continue }
                key = "messages.unmountSuccess"
            case .restore:
                guard MountTable.isReadOnlyOnly(devicePath: device.devicePath, mounts: mounts) else { continue }
                key = "messages.restoreSuccess"
            }
            try await assertDeviceNodePresent(device)
            if operation == .mount { writeMarker(device.disk) } else { clearMarker(device.disk) }
            return DeviceActionSuccess(key: key)
        }
        throw AppError.userMessage(L10n.t("settings.authorization.operationFailed"))
    }

    /// 只排除明确的用户取消，不按错误文案或任务状态推断。
    private static func isUserCancellation(_ error: Error) -> Bool {
        if case AppError.cancelled = error { return true }
        return false
    }

    /// 自动修复已写盘。由最外层操作决定报告修复还是改名后的重挂载失败。
    private struct CancelledAfterRepair: Error {}

    func mount(_ device: NTFSDevice, passwordOverride: String? = nil) async throws -> DeviceActionSuccess {
        // 点击时先检查，不让旧快照掩盖具体原因，也不为不可用的扩展索取密码。
        try await assertControlPlaneReady()
        let probePassword = try await assertNTFSPartitionForMount(device, passwordOverride: passwordOverride)
        let password: String
        if let passwordOverride {
            password = passwordOverride
        } else if let probePassword {
            password = probePassword
        } else {
            password = try await askPassword("messages.passwordDialog.mountDevice", ["name": device.volumeName])
        }
        switch backend {
        case .fsKit:
            // 控制面接通后只走 FSKit 数据面；失败即失败，绝不静默切 ntfs-3g。
            return try await mountWithFSKit(device, passwordOverride: password, readOnly: false)
        case .ntfs3gCompatibility:
            do {
                return try await mountWithNTFS3G(device, passwordOverride: password)
            } catch is CancelledAfterRepair {
                throw AppError.coded("REPAIR_REMOUNT_FAILED:\(AppError.cancelled.localizedDescription)")
            }
        }
    }

    private func mountWithFSKit(
        _ device: NTFSDevice,
        passwordOverride: String?,
        readOnly: Bool
    ) async throws -> DeviceActionSuccess {
        var password: String
        if let passwordOverride {
            password = passwordOverride
        } else {
            password = try await askPassword("messages.passwordDialog.mountDevice", ["name": device.volumeName])
        }
        try await beginMountExecution()
        if device.isMounted && !device.isUnmounted {
            try await unmountIfPresent(device, password: &password, refreshKey: "messages.passwordDialog.mountDevice")
        }
        // 旧标记不能跨越这次重挂载，只有挂载表确认读写后才能重新写入。
        clearMarker(device.disk)
        let message = try await mountFSKitVolume(device, readOnly: readOnly, password: &password)
        writeMarker(device.disk)
        return message
    }

    // FSKit 内部会回退并包装错误；取消后拦住同次调用的后续命令，并还原取消信号。
    private func mountFSKitVolume(_ device: NTFSDevice, readOnly: Bool, password: inout String) async throws -> DeviceActionSuccess {
        var cancelled = false
        do {
            return try await FSKitMountService.mount(
                device: device,
                readOnly: readOnly,
                run: { args, password, refreshKey, name, timeout in
                    guard !cancelled else { throw AppError.cancelled }
                    do {
                        return try await self.run(args, password: &password, refreshKey: refreshKey, name: name, timeout: timeout)
                    } catch AppError.cancelled {
                        cancelled = true
                        throw AppError.cancelled
                    }
                },
                password: &password
            )
        } catch where cancelled {
            throw AppError.cancelled
        }
    }

    private func mountWithNTFS3G(_ device: NTFSDevice, passwordOverride: String?) async throws -> DeviceActionSuccess {
        guard let raw = await PathLookup.ntfs3g() else { throw AppError.ntfs3gMissing }
        let ntfs3g = try PathLookup.resolvedNTFS3G(raw)
        let fuseEnv = try FuseLibrary.launchEnv()
        var password: String
        if let passwordOverride {
            password = passwordOverride
        } else {
            password = try await askPassword("messages.passwordDialog.mountDevice", ["name": device.volumeName])
        }
        executionChanged(true)
        if device.isMounted && !device.isUnmounted {
            try await unmountIfPresent(device, password: &password, refreshKey: "messages.passwordDialog.mountDevice")
        }
        clearMarker(device.disk)
        let mounted = try await attachNTFS3G(
            device,
            ntfs3g: ntfs3g,
            fuseEnv: fuseEnv,
            password: &password
        )
        if !mounted {
            throw AppError.failed("挂载失败")
        }
        writeMarker(device.disk)
        return DeviceActionSuccess(key: "messages.mountSuccess")
    }

    func unmount(_ device: NTFSDevice) async throws -> DeviceActionSuccess {
        try await assertNTFSPartition(device)
        var password = try await askPassword("messages.passwordDialog.unmountDevice", ["name": device.volumeName])
        executionChanged(true)
        try await unmountBestEffort(
            device,
            password: &password,
            refreshKey: "messages.passwordDialog.unmountDevice",
            failure: "卸载失败"
        )
        clearMarker(device.disk)
        return DeviceActionSuccess(key: "messages.unmountSuccess")
    }

    func restore(_ device: NTFSDevice) async throws -> DeviceActionSuccess {
        try await assertControlPlaneReady()
        try await assertNTFSPartition(device)
        var password = try await askPassword("messages.passwordDialog.restoreToReadOnly", ["name": device.volumeName])
        try await beginMountExecution()
        try await unmountUntilGone(
            device,
            password: &password,
            refreshKey: "messages.passwordDialog.restoreToReadOnly",
            failure: "卸载失败，无法还原只读模式"
        )
        clearMarker(device.disk)
        // 内核卸完后 Disk Arbitration 可能抢挂。短等再核对，避免 1 秒窗口里又挂上读写。
        try await Task.sleep(nanoseconds: 300_000_000)
        if MountTable.hasReadWrite(devicePath: device.devicePath, mounts: try await MountTable.current()) {
            try await unmountUntilGone(
                device,
                password: &password,
                refreshKey: "messages.passwordDialog.restoreToReadOnly",
                failure: "卸载失败，无法还原只读模式"
            )
        }
        switch backend {
        case .fsKit:
            if MountTable.isReadOnlyOnly(devicePath: device.devicePath, mounts: try await MountTable.current()) {
                return DeviceActionSuccess(key: "messages.restoreSuccess")
            }
            // FSKit 默认可写；还原只读必须显式 rdonly，不能走无选项 mount。
            _ = try await mountFSKitVolume(unmounted(device), readOnly: true, password: &password)
            try await assertMountedReadOnly(device.devicePath)
        case .ntfs3gCompatibility:
            try await mountReadOnly(device, password: &password, refreshKey: "messages.passwordDialog.restoreToReadOnly")
        }
        return DeviceActionSuccess(key: "messages.restoreSuccess")
    }

    func eject(_ device: NTFSDevice) async throws -> DeviceActionSuccess {
        try await assertNTFSPartition(device, forEject: true)
        // diskutil 会先卸载分区再推出介质。校验仍针对选中的 NTFS 卷，推出明确指向其整盘。
        let parent = DiskSafety.parentDiskPath(device.devicePath)
        guard DiskSafety.isWholeDisk(parent) else { throw AppError.invalidPath }
        executionChanged(true)
        let result = try await Shell.run("/usr/sbin/diskutil", ["eject", parent], timeout: 12, interruptOnCancel: false)
        if !result.ok { throw AppError.failed("推出设备失败: \(result.text)") }
        clearMarker(device.disk)
        return DeviceActionSuccess(key: "messages.ejectSuccess")
    }

    func repair(_ device: NTFSDevice) async throws -> DeviceActionSuccess {
        try requireCompatibilityBackend()
        try await assertNTFSPartition(device)
        guard DiskSafety.isMountableNode(device.devicePath) else { throw AppError.coded("REPAIR_INVALID_PATH") }
        let ntfsfix = try await ntfsfixPath()
        let refreshKey = "messages.passwordDialog.repairDevice"
        var password = try await askPassword(refreshKey, ["name": device.volumeName])
        executionChanged(true)
        do {
            try await unmountIfPresent(device, password: &password, refreshKey: refreshKey)
        } catch where !Self.isUserCancellation(error) {
            throw AppError.coded("REPAIR_UNMOUNT_FAILED:\(error.localizedDescription)")
        }
        clearMarker(device.disk)
        try await Task.sleep(nanoseconds: 500_000_000)
        do {
            _ = try await run([ntfsfix, device.devicePath], password: &password, refreshKey: refreshKey, name: device.volumeName)
        } catch where !Self.isUserCancellation(error) {
            throw AppError.coded("REPAIR_FILESYSTEM_FAILED:\(error.localizedDescription)")
        }
        try await Task.sleep(nanoseconds: 500_000_000)
        do {
            // ntfsfix 已确认文件系统类型。修复后一律只读，不恢复先前的写入权限。
            try await remountTrustedPartition(
                device,
                volumeName: device.volumeName,
                volumePath: device.volume,
                wasReadOnly: true,
                password: &password,
                refreshKey: refreshKey
            )
        } catch {
            throw AppError.coded("REPAIR_REMOUNT_FAILED:\(error.localizedDescription)")
        }
        return DeviceActionSuccess(key: "messages.repairSuccess")
    }

    func rename(_ device: NTFSDevice, to newName: String) async throws -> DeviceActionSuccess {
        try requireCompatibilityBackend()
        try await assertNTFSPartition(device)
        guard DiskSafety.isMountableNode(device.devicePath) else { throw AppError.coded("RENAME_INVALID_PATH") }
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.count > 32 || trimmed.range(of: #"[\\/:*?"<>|]"#, options: .regularExpression) != nil || trimmed.rangeOfCharacter(from: .controlCharacters) != nil {
            throw AppError.coded("RENAME_INVALID_NAME")
        }
        let mounts = try await MountTable.current()
        var renamed = device
        renamed.volumeName = trimmed
        renamed.volume = ""
        let newVolume = VolumeMountPoint.allocate(for: renamed, mounts: mounts)
        guard DiskSafety.isSafeMountPoint(newVolume) else {
            throw AppError.coded("RENAME_INVALID_NAME")
        }
        guard let ntfslabel = PathLookup.sibling(of: await PathLookup.ntfs3g(), named: "ntfslabel") else {
            throw AppError.coded("RENAME_TOOL_MISSING")
        }
        let wasReadOnly = device.isReadOnly
        var password = try await askPassword("messages.passwordDialog.renameDevice", ["name": device.volumeName])
        do {
            try await unmountIfPresent(device, password: &password, refreshKey: "messages.passwordDialog.renameDevice")
        } catch where !Self.isUserCancellation(error) {
            throw AppError.coded("RENAME_UNMOUNT_FAILED:\(error.localizedDescription)")
        }
        clearMarker(device.disk)
        try await Task.sleep(nanoseconds: 500_000_000)
        do {
            // 卷已卸载：先常规写标；dirty / scheduled-for-check 时再用 -f（ntfslabel 官方提示）。
            try await writeVolumeLabel(
                ntfslabel: ntfslabel,
                devicePath: device.devicePath,
                label: trimmed,
                password: &password,
                volumeName: device.volumeName
            )
        } catch where !Self.isUserCancellation(error) {
            throw AppError.coded("RENAME_LABEL_FAILED:\(error.localizedDescription)")
        }
        // GPT 分区名仅作 diskutil 侧装饰；SIP 常拒绝 gpt label，失败不回滚已写入的 NTFS 卷标。
        try await refreshGPTNameBestEffort(device, newName: trimmed, password: &password)
        try await Task.sleep(nanoseconds: 500_000_000)
        do {
            // ntfslabel 成功已证明目标是 NTFS；卸载后 diskutil personality 常误报，
            // 不能再走 mount() 内的 assertNTFSPartition，否则会出现“已改名却报失败”。
            try await remountTrustedPartition(
                device,
                volumeName: trimmed,
                volumePath: newVolume,
                wasReadOnly: wasReadOnly,
                password: &password,
                refreshKey: "messages.passwordDialog.renameDevice"
            )
        } catch {
            throw AppError.coded("RENAME_REMOUNT_FAILED:\(error.localizedDescription)")
        }
        if device.volume.hasPrefix("/Volumes/"), device.volume != newVolume,
           DiskSafety.isSafeMountPoint(device.volume),
           FileManager.default.fileExists(atPath: device.volume) {
            _ = try? await run(["rmdir", device.volume], password: &password, refreshKey: "messages.passwordDialog.renameDevice", name: device.volumeName)
        }
        return DeviceActionSuccess(key: "messages.renameSuccess", params: ["newName": trimmed])
    }

    func format(_ device: NTFSDevice) async throws -> DeviceActionSuccess {
        try requireCompatibilityBackend()
        try await assertNTFSPartition(device)
        guard DiskSafety.isPartition(device.devicePath),
              device.hasStableFormatIdentity,
              device.canFormat else { throw AppError.formatNotAllowed }
        let parent = DiskSafety.parentDiskPath(device.devicePath)
        guard DiskSafety.isWholeDisk(parent) else { throw AppError.formatNotAllowed }
        try await assertFormattable(parent, partition: device)
        guard let mkntfs = PathLookup.sibling(of: await PathLookup.ntfs3g(), named: "mkntfs") else {
            throw AppError.coded("FORMAT_TOOL_MISSING")
        }
        let volumeName = DiskSafety.sanitizeVolumeName(device.volumeName)
        var password = try await askPassword("messages.passwordDialog.formatDevice", ["name": volumeName])

        // The password sheet can remain open while a disk is removed or reassigned. Recheck the destructive target immediately before eraseDisk.
        try await assertNTFSPartition(device)
        try await assertFormattable(parent, partition: device)
        executionChanged(true)
        do {
            _ = try await run(["diskutil", "eraseDisk", "ExFAT", volumeName, "GPT", parent], password: &password, refreshKey: "messages.passwordDialog.formatDevice", name: volumeName, timeout: 120)
        } catch where !Self.isUserCancellation(error) {
            throw AppError.coded("FORMAT_ERASE_FAILED:\(error.localizedDescription)")
        }
        clearMarker(device.disk)
        try await Task.sleep(nanoseconds: 500_000_000)
        do {
            _ = try await run(["diskutil", "unmountDisk", "force", parent], password: &password, refreshKey: "messages.passwordDialog.formatDevice", name: volumeName)
        } catch {
            if Self.canRetryCommand(error) { await bestEffortUnmountDisk(parent) }
            throw AppError.coded("FORMAT_UNMOUNT_FAILED:\(error.localizedDescription)")
        }
        try await Task.sleep(nanoseconds: 500_000_000)
        // 查询失败或目标已变化时，不能再用旧盘号执行清理命令。
        guard let dataPath = await gptDataPartition(parent) else {
            throw AppError.userMessage(L10n.t("errors.formatIdentity"))
        }
        try await assertPostEraseTarget(parent: parent, dataPath: dataPath)
        do {
            _ = try await run([mkntfs, "-Q", "-L", volumeName, dataPath], password: &password, refreshKey: "messages.passwordDialog.formatDevice", name: volumeName, timeout: 120)
        } catch {
            if Self.canRetryCommand(error) { await bestEffortUnmountDisk(parent) }
            throw AppError.coded("FORMAT_MKNTFS_FAILED:\(error.localizedDescription)")
        }
        try await Task.sleep(nanoseconds: 500_000_000)
        let remount = try await Shell.run("/usr/sbin/diskutil", ["mountDisk", parent], timeout: 12, interruptOnCancel: false)
        if !remount.ok {
            await bestEffortUnmountDisk(parent)
            throw AppError.coded("FORMAT_REMOUNT_FAILED:\(remount.text)")
        }
        return DeviceActionSuccess(key: "messages.formatSuccess", params: ["name": volumeName])
    }

    private func assertControlPlaneReady() async throws {
        guard backend == .fsKit else { return }
        let state = await probeFSKit()
        MountBackendPolicy.updateControlPlaneState(state)
        guard state.isControlPlaneAvailable else {
            throw AppError.userMessage(L10n.fsKitDiagnosticText(state.diagnostic ?? .controlPlaneUnavailable))
        }
    }

    /// 密码窗口可能停留很久。重新核实后才能进入执行阶段、卸载原卷或清除标记。
    func beginMountExecution() async throws {
        try await assertControlPlaneReady()
        executionChanged(true)
    }

    private func requireCompatibilityBackend() throws {
        guard backend == .ntfs3gCompatibility else {
            throw AppError.ntfs3gCompatibilityNotSelected
        }
    }

    private func unmounted(_ device: NTFSDevice) -> NTFSDevice {
        var next = device
        next.isMounted = false
        next.isUnmounted = true
        return next
    }

    private func isPresentInMountTable(_ devicePath: String) async throws -> Bool {
        try await MountTable.current().contains { $0.devicePath == devicePath }
    }

    private func isMountedReadWrite(_ devicePath: String) async throws -> Bool {
        MountTable.hasReadWrite(devicePath: devicePath, mounts: try await MountTable.current())
    }

    /// 已经不在挂载表里就当卸载成功，避免同名卷误伤后把「not currently mounted」堆成错误框。
    /// 同一节点可能叠着原生只读和 ntfs-3g 读写两行，必须卸到一行都不剩。
    private func unmountBestEffort(
        _ device: NTFSDevice,
        password: inout String,
        refreshKey: String,
        failure: String
    ) async throws {
        try await unmountUntilGone(device, password: &password, refreshKey: refreshKey, failure: failure)
    }

    private func unmountUntilGone(
        _ device: NTFSDevice,
        password: inout String,
        refreshKey: String,
        failure: String
    ) async throws {
        try await Self.unmountUntilGone(
            failure: failure,
            attempts: {
                let mounts = MountTable.rows(for: device.devicePath, in: try await MountTable.current())
                if mounts.isEmpty { return nil }
                let points = mounts.map(\.mountPoint)
                probeRemovableVolumeAccess(points)
                return VolumeUnmount.attempts(devicePath: device.devicePath, mountPoints: points)
            },
            isPresent: { try await isPresentInMountTable(device.devicePath) },
            perform: { try await performUnmount($0, password: &password, refreshKey: refreshKey, name: device.volumeName) }
        )
    }

    static func unmountUntilGone(
        failure: String,
        attempts: () async throws -> [VolumeUnmount.Attempt]?,
        isPresent: () async throws -> Bool,
        perform: (VolumeUnmount.Attempt) async throws -> Void
    ) async throws {
        var lastError: Error?
        var sawNotPermitted = false
        for _ in 1...4 {
            try Task.checkCancellation()
            guard let round = try await attempts() else { return }
            guard !round.isEmpty else { throw AppError.invalidPath }
            for attempt in round {
                // 状态查询失败时，不能把未知当成卸载成功，也不能继续升级为强制卸载。
                guard try await isPresent() else { return }
                try Task.checkCancellation()
                do {
                    try await perform(attempt)
                } catch AppError.incorrectPassword {
                    throw AppError.incorrectPassword
                } catch where Self.canRetryCommand(error) {
                    let issue = VolumeUnmount.classify(error.localizedDescription)
                    if issue == .alreadyUnmounted { continue }
                    if issue == .notPermitted { sawNotPermitted = true }
                    lastError = error
                }
            }
            guard try await isPresent() else { return }
            if sawNotPermitted { break }
        }
        throw VolumeUnmount.finishError(
            sawNotPermitted: sawNotPermitted, lastError: lastError, fallback: "\(failure): 仍有挂载记录"
        )
    }

    // 超时后系统服务可能还在处理上一条请求，不能立刻换通道重发。
    private static func canRetryCommand(_ error: Error) -> Bool {
        if case AppError.timeout = error { return false }
        if case AppError.mountTimeout = error { return false }
        return !isUserCancellation(error) && !(error is CancellationError)
    }

    private func performUnmount(
        _ attempt: VolumeUnmount.Attempt,
        password: inout String,
        refreshKey: String,
        name: String
    ) async throws {
        if attempt.privileged {
            _ = try await run(
                attempt.argv,
                password: &password,
                refreshKey: refreshKey,
                name: name
            )
            return
        }
        let result = try await Shell.run(attempt.executable, attempt.arguments, timeout: 8, interruptOnCancel: false)
        if result.ok { return }
        let text = result.text
        if VolumeUnmount.classify(text) == .alreadyUnmounted { return }
        throw AppError.failed(text.isEmpty ? "退出码 \(result.status)" : text)
    }

    /// 触发「可移动卷」TCC 提示。没有 usage description 时系统会直接 EPERM。
    private func probeRemovableVolumeAccess(_ mountPoints: [String]) {
        for point in mountPoints where DiskSafety.isSafeMountPoint(point) {
            _ = try? FileManager.default.contentsOfDirectory(atPath: point)
        }
    }

    private func unmountIfPresent(
        _ device: NTFSDevice,
        password: inout String,
        refreshKey: String,
        failure: String = "卸载失败"
    ) async throws {
        guard try await isPresentInMountTable(device.devicePath) else { return }
        try await unmountUntilGone(device, password: &password, refreshKey: refreshKey, failure: failure)
    }

    private static let ntfs3gMountTimeout: TimeInterval = 30

    /// 按占用情况让出 `新加卷` / `新加卷 1`。撞车时再分配一次；已经是读写则视为成功。
    /// 脏卷先 ntfsfix 一次再挂；修完仍失败才把 unclean 映射给界面。
    private func attachNTFS3G(
        _ device: NTFSDevice,
        ntfs3g: String,
        fuseEnv: [String: String],
        password: inout String
    ) async throws -> Bool {
        var lastError: Error?
        var used = Set<String>()
        var recovered = false
        for _ in 1...3 {
            if try await isMountedReadWrite(device.devicePath) { return true }
            let mountPoint = VolumeMountPoint.allocate(for: device, mounts: try await MountTable.current())
            guard DiskSafety.isSafeMountPoint(mountPoint), !used.contains(mountPoint) else { break }
            used.insert(mountPoint)
            do {
                try await runNTFS3G(
                    device,
                    at: mountPoint,
                    ntfs3g: ntfs3g,
                    fuseEnv: fuseEnv,
                    password: &password
                )
                return true
            } catch AppError.timeout {
                throw AppError.mountTimeout(seconds: Int(Self.ntfs3gMountTimeout))
            } catch AppError.cancelled where recovered {
                throw CancelledAfterRepair()
            } catch where !Self.isUserCancellation(error) {
                lastError = NTFSMountIssue.mapped(error)
                if try await isMountedReadWrite(device.devicePath) { return true }
                if !recovered, NTFSMountIssue.isUnclean(error) {
                    recovered = true
                    used.removeAll()
                    do {
                        try await recoverDirtyVolume(device, password: &password)
                    } catch where !Self.isUserCancellation(error) {
                        throw NTFSMountIssue.mapped(error)
                    }
                }
            }
        }
        if try await isMountedReadWrite(device.devicePath) { return true }
        if let lastError { throw NTFSMountIssue.mapped(lastError) }
        return false
    }

    private func runNTFS3G(
        _ device: NTFSDevice,
        at mountPoint: String,
        ntfs3g: String,
        fuseEnv: [String: String],
        password: inout String
    ) async throws {
        _ = try await run(
            ["mkdir", "-p", mountPoint],
            password: &password,
            refreshKey: "messages.passwordDialog.mountDevice",
            name: device.volumeName,
            timeout: Self.ntfs3gMountTimeout
        )
        let uid = getuid()
        let gid = getgid()
        let volname = VolumeMountPoint.fuseVolumeName(fromMountPoint: mountPoint)
        let args = [
            ntfs3g, "-olocal", "-oallow_other", "-oauto_xattr",
            "-ouid=\(uid)", "-ogid=\(gid)", "-ovolname=\(volname)",
            "-onoatime", device.devicePath, mountPoint
        ]
        _ = try await run(
            args,
            password: &password,
            refreshKey: "messages.passwordDialog.mountDeviceRetry",
            name: device.volumeName,
            timeout: Self.ntfs3gMountTimeout,
            extraEnv: fuseEnv
        )
    }

    /// 系统原生只读挂载。FSKit/xntfs 默认 RW，必须带 readOnly。
    /// 同名卷不能走无挂载点的 diskutil mount：第二块「新加卷」会去抢 `/Volumes/新加卷`。
    private func mountReadOnly(
        _ device: NTFSDevice,
        password: inout String,
        refreshKey: String
    ) async throws {
        if MountTable.isReadOnlyOnly(devicePath: device.devicePath, mounts: try await MountTable.current()) {
            return
        }
        if MountTable.hasReadWrite(devicePath: device.devicePath, mounts: try await MountTable.current()) {
            try await unmountUntilGone(
                device,
                password: &password,
                refreshKey: refreshKey,
                failure: "卸载失败，无法还原只读模式"
            )
        }
        let mountPoint = VolumeMountPoint.allocate(for: device, mounts: try await MountTable.current())
        guard DiskSafety.isSafeMountPoint(mountPoint) else { throw AppError.invalidPath }
        _ = try await run(
            ["mkdir", "-p", mountPoint],
            password: &password,
            refreshKey: refreshKey,
            name: device.volumeName
        )
        do {
            _ = try await run(
                ["diskutil", "mount", "readOnly", "-mountPoint", mountPoint, device.devicePath],
                password: &password,
                refreshKey: refreshKey,
                name: device.volumeName
            )
        } catch where Self.canRetryCommand(error) {
            do {
                _ = try await run(
                    ["mount", "-t", "ntfs", "-o", "rdonly", device.devicePath, mountPoint],
                    password: &password,
                    refreshKey: refreshKey,
                    name: device.volumeName
                )
            } catch where Self.canRetryCommand(error) {
                let fallback = try await Shell.run(
                    "/usr/sbin/diskutil",
                    ["mount", "readOnly", "-mountPoint", mountPoint, device.devicePath],
                    timeout: 8, interruptOnCancel: false
                )
                guard fallback.ok else {
                    throw AppError.failed("还原只读挂载失败: \(fallback.text.isEmpty ? error.localizedDescription : fallback.text)")
                }
            }
        }
        try await assertMountedReadOnly(device.devicePath)
    }

    /// 确认内核挂载表已带 read-only，避免“看似成功、实际仍可写”。
    /// 同一节点若还留着 ntfs-3g 读写行，第一行只读不能当作成功。
    private func assertMountedReadOnly(_ devicePath: String) async throws {
        guard MountTable.isReadOnlyOnly(devicePath: devicePath, mounts: try await MountTable.current()) else {
            throw AppError.userMessage(L10n.t("errors.readOnly"))
        }
    }

    /// 写 NTFS 卷标。脏卷（scheduled for check）在已卸载前提下用 -f 重试。
    private func writeVolumeLabel(
        ntfslabel: String,
        devicePath: String,
        label: String,
        password: inout String,
        volumeName: String
    ) async throws {
        do {
            _ = try await run(
                [ntfslabel, devicePath, label],
                password: &password,
                refreshKey: "messages.passwordDialog.renameDevice",
                name: volumeName
            )
        } catch where !Self.isUserCancellation(error) {
            guard NTFSMountIssue.isUnclean(error) else { throw error }
            _ = try await run(
                [ntfslabel, "-f", devicePath, label],
                password: &password,
                refreshKey: "messages.passwordDialog.renameDevice",
                name: volumeName
            )
        }
    }

    /// 已卸载前提下清 dirty bit。修完由调用方再挂，不在这里抢挂载点。
    private func recoverDirtyVolume(_ device: NTFSDevice, password: inout String) async throws {
        guard DiskSafety.isMountableNode(device.devicePath) else { throw AppError.uncleanVolume }
        let ntfsfix = try await ntfsfixPath()
        try await unmountIfPresent(
            device,
            password: &password,
            refreshKey: "messages.passwordDialog.mountDevice"
        )
        do {
            _ = try await run(
                [ntfsfix, device.devicePath],
                password: &password,
                refreshKey: "messages.passwordDialog.mountDevice",
                name: device.volumeName
            )
        } catch where !Self.isUserCancellation(error) {
            throw NTFSMountIssue.mapped(error)
        }
        try await Task.sleep(nanoseconds: 500_000_000)
    }

    private func run(
        _ args: [String],
        password: inout String,
        refreshKey: String,
        name: String,
        timeout: TimeInterval = 30,
        extraEnv: [String: String] = [:]
    ) async throws -> ShellResult {
        do {
            return try await Privilege.sudo(args, password: password, timeout: timeout, extraEnv: extraEnv)
        } catch AppError.incorrectPassword {
            try await rejectPassword()
            executionChanged(false)
            password = try await askPassword(refreshKey, ["name": name])
            executionChanged(true)
            return try await Privilege.sudo(args, password: password, timeout: timeout, extraEnv: extraEnv)
        }
    }

    private func ntfsfixPath() async throws -> String {
        if let path = PathLookup.sibling(of: await PathLookup.ntfs3g(), named: "ntfsfix") { return path }
        throw AppError.missingTool("ntfsfix not found. Install ntfs-3g-mac before repairing an NTFS volume.")
    }

    /// 尝试同步 GPT 分区名。失败可忽略：用户可见卷名来自 NTFS 卷标 / 挂载 volname。
    private func refreshGPTNameBestEffort(_ device: NTFSDevice, newName: String, password: inout String) async throws {
        let parent = DiskSafety.parentDiskPath(device.devicePath)
        guard parent != device.devicePath else { return }
        guard let index = DiskSafety.partitionIndex(device.disk) else { return }
        // 不 force unmount 整盘：只写 GPT 名，避免拖垮同盘其他分区。
        let raw = parent.replacingOccurrences(of: "/dev/disk", with: "/dev/rdisk")
        do {
            _ = try await run(
                ["gpt", "label", "-f", "-i", index, "-l", newName, raw],
                password: &password,
                refreshKey: "messages.passwordDialog.renameDevice",
                name: device.volumeName
            )
        } catch where !Self.canRetryCommand(error) {
            // 卷标已写入，但取消或超时后不能与仍在处理的 GPT 命令抢挂载。
            throw AppError.coded("RENAME_REMOUNT_FAILED:\(error.localizedDescription)")
        } catch {
            return
        }
    }

    /// 工具链（ntfslabel/ntfsfix）已证明目标是 NTFS 后的 remount。
    /// 只确认设备节点仍在，不依赖 diskutil personality（卸载后常误报）。
    private func remountTrustedPartition(
        _ device: NTFSDevice,
        volumeName: String,
        volumePath: String,
        wasReadOnly: Bool,
        password: inout String,
        refreshKey: String
    ) async throws {
        try await assertDeviceNodePresent(device)
        var lastError: Error?
        for attempt in 1...3 {
            do {
                if wasReadOnly {
                    var target = device
                    target.volumeName = volumeName
                    if DiskSafety.isSafeMountPoint(volumePath) {
                        target.volume = volumePath
                    }
                    try await mountReadOnly(
                        target,
                        password: &password,
                        refreshKey: refreshKey
                    )
                } else {
                    var next = unmounted(device)
                    next.volumeName = volumeName
                    if DiskSafety.isSafeMountPoint(volumePath) {
                        next.volume = volumePath
                    }
                    _ = try await mountWithNTFS3G(next, passwordOverride: password)
                }
                return
            } catch is CancelledAfterRepair {
                // 外层修复/改名已负责报告部分完成，不再重试或重复包装修复警告。
                throw AppError.cancelled
            } catch where Self.canRetryCommand(error) {
                lastError = error
                // 仅对可重试错误退避。超时后系统可能仍在完成上一次挂载。
                if attempt < 3 {
                    try await Task.sleep(nanoseconds: UInt64(attempt) * 700_000_000)
                    try await assertDeviceNodePresent(device)
                }
            }
        }
        throw lastError ?? AppError.failed("重新挂载失败")
    }

    private func bestEffortUnmountDisk(_ parent: String) async {
        guard DiskSafety.isWholeDisk(parent) else { return }
        _ = try? await Shell.run(
            "/usr/sbin/diskutil", ["unmountDisk", "force", parent], timeout: 8, interruptOnCancel: false
        )
    }

    private func gptDataPartition(_ parent: String) async -> String? {
        let result = await Shell.runQuiet("/usr/sbin/diskutil", ["list", parent], timeout: 5)
        guard result.ok else { return nil }
        return DiskSafety.dataPartition(fromListOutput: result.stdout, parent: parent)
    }

    private func writeMarker(_ disk: String) {
        FileManager.default.createFile(atPath: DiskSafety.mountMarkerPath(disk: disk), contents: Data())
    }

    private func clearMarker(_ disk: String) {
        DiskSafety.clearMountMarker(disk: disk)
    }
}
