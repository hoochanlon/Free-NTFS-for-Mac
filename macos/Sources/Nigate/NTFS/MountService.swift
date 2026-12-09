import Foundation
import NigateFSKitCore

@MainActor
struct MountService {
    let backend: NigateMountBackend
    var askPassword: (String, [String: String]) async throws -> String

    func mount(_ device: NTFSDevice, passwordOverride: String? = nil) async throws -> String {
        try validateBackend()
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
            return try await mountWithNTFS3G(device, passwordOverride: password)
        }
    }

    private func mountWithFSKit(
        _ device: NTFSDevice,
        passwordOverride: String?,
        readOnly: Bool
    ) async throws -> String {
        var password: String
        if let passwordOverride {
            password = passwordOverride
        } else {
            password = try await askPassword("messages.passwordDialog.mountDevice", ["name": device.volumeName])
        }
        if device.isMounted && !device.isUnmounted {
            try await unmountIfPresent(device, password: &password, refreshKey: "messages.passwordDialog.mountDevice")
        }
        let message = try await FSKitMountService.mount(
            device: device,
            readOnly: readOnly,
            run: { args, password, refreshKey, name, timeout in
                try await self.run(args, password: &password, refreshKey: refreshKey, name: name, timeout: timeout)
            },
            password: &password
        )
        writeMarker(device.disk)
        return message
    }

    private func mountWithNTFS3G(_ device: NTFSDevice, passwordOverride: String?) async throws -> String {
        guard let raw = await PathLookup.ntfs3g() else { throw AppError.ntfs3gMissing }
        let ntfs3g = try PathLookup.resolvedNTFS3G(raw)
        let fuseEnv = try FuseLibrary.launchEnv()
        var password: String
        if let passwordOverride {
            password = passwordOverride
        } else {
            password = try await askPassword("messages.passwordDialog.mountDevice", ["name": device.volumeName])
        }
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
        return "设备 \(device.volumeName) 已成功挂载为读写模式"
    }

    func unmount(_ device: NTFSDevice) async throws -> String {
        try validateBackend()
        try await assertNTFSPartition(device)
        var password = try await askPassword("messages.passwordDialog.unmountDevice", ["name": device.volumeName])
        try await unmountBestEffort(
            device,
            password: &password,
            refreshKey: "messages.passwordDialog.unmountDevice",
            failure: "卸载失败"
        )
        clearMarker(device.disk)
        return "设备 \(device.volumeName) 已卸载"
    }

    func restore(_ device: NTFSDevice) async throws -> String {
        try validateBackend()
        try await assertNTFSPartition(device)
        var password = try await askPassword("messages.passwordDialog.restoreToReadOnly", ["name": device.volumeName])
        try await unmountUntilGone(
            device,
            password: &password,
            refreshKey: "messages.passwordDialog.restoreToReadOnly",
            failure: "卸载失败，无法还原只读模式"
        )
        clearMarker(device.disk)
        // 内核卸完后 Disk Arbitration 可能抢挂。短等再核对，避免 1 秒窗口里又挂上读写。
        try await Task.sleep(nanoseconds: 300_000_000)
        if MountTable.hasReadWrite(devicePath: device.devicePath, mounts: await currentMounts()) {
            try await unmountUntilGone(
                device,
                password: &password,
                refreshKey: "messages.passwordDialog.restoreToReadOnly",
                failure: "卸载失败，无法还原只读模式"
            )
        }
        switch backend {
        case .fsKit:
            if MountTable.isReadOnlyOnly(devicePath: device.devicePath, mounts: await currentMounts()) {
                return "设备 \(device.volumeName) 已还原为只读模式"
            }
            // FSKit 默认可写；还原只读必须显式 rdonly，不能走无选项 mount。
            _ = try await FSKitMountService.mount(
                device: unmounted(device),
                readOnly: true,
                run: { args, password, refreshKey, name, timeout in
                    try await self.run(args, password: &password, refreshKey: refreshKey, name: name, timeout: timeout)
                },
                password: &password
            )
            try await assertMountedReadOnly(device.devicePath)
        case .ntfs3gCompatibility:
            try await mountReadOnly(device, password: &password, refreshKey: "messages.passwordDialog.restoreToReadOnly")
        }
        return "设备 \(device.volumeName) 已还原为只读模式"
    }

    func eject(_ device: NTFSDevice) async throws -> String {
        try validateBackend()
        try await assertNTFSPartition(device)
        let result = await Shell.runQuiet("/usr/sbin/diskutil", ["eject", device.devicePath], timeout: 12)
        if !result.ok { throw AppError.failed("推出设备失败: \(result.text)") }
        clearMarker(device.disk)
        return "设备 \(device.volumeName) 已推出，可以安全拔出"
    }

    func reset(_ device: NTFSDevice) async throws -> String {
        try requireCompatibilityBackend()
        try await assertNTFSPartition(device)
        guard DiskSafety.isMountableNode(device.devicePath) else { throw AppError.coded("REPAIR_INVALID_PATH") }
        let ntfsfix = try await ntfsfixPath()
        var password = try await askPassword("messages.passwordDialog.resetDevice", ["name": device.volumeName])
        try await unmountIfPresent(device, password: &password, refreshKey: "messages.passwordDialog.resetDevice")
        clearMarker(device.disk)
        try await Task.sleep(nanoseconds: 500_000_000)
        _ = try await run([ntfsfix, device.devicePath], password: &password, refreshKey: "messages.passwordDialog.resetDevice", name: device.volumeName)
        try await Task.sleep(nanoseconds: 500_000_000)
        // ntfsfix 成功后 personality 常误报，跳过 assertNTFSPartition。
        try await remountTrustedPartition(
            device,
            volumeName: device.volumeName,
            volumePath: device.volume,
            wasReadOnly: true,
            password: &password,
            refreshKey: "messages.passwordDialog.resetDevice"
        )
        return "设备 \(device.volumeName) 已重置并重新挂载为只读模式"
    }

    func repair(_ device: NTFSDevice) async throws -> String {
        try requireCompatibilityBackend()
        try await assertNTFSPartition(device)
        guard DiskSafety.isMountableNode(device.devicePath) else { throw AppError.coded("REPAIR_INVALID_PATH") }
        let ntfsfix = try await ntfsfixPath()
        let wasReadOnly = device.isReadOnly
        var password = try await askPassword("messages.passwordDialog.repairDevice", ["name": device.volumeName])
        do {
            try await unmountIfPresent(device, password: &password, refreshKey: "messages.passwordDialog.repairDevice")
        } catch {
            throw AppError.coded("REPAIR_UNMOUNT_FAILED:\(error.localizedDescription)")
        }
        clearMarker(device.disk)
        try await Task.sleep(nanoseconds: 500_000_000)
        do {
            _ = try await run([ntfsfix, device.devicePath], password: &password, refreshKey: "messages.passwordDialog.repairDevice", name: device.volumeName)
        } catch {
            throw AppError.coded("REPAIR_FILESYSTEM_FAILED:\(error.localizedDescription)")
        }
        try await Task.sleep(nanoseconds: 500_000_000)
        do {
            // 同 rename：工具链已证明是 NTFS，remount 不再依赖 diskutil personality。
            try await remountTrustedPartition(
                device,
                volumeName: device.volumeName,
                volumePath: device.volume,
                wasReadOnly: wasReadOnly,
                password: &password,
                refreshKey: "messages.passwordDialog.repairDevice"
            )
        } catch {
            throw AppError.coded("REPAIR_REMOUNT_FAILED:\(error.localizedDescription)")
        }
        return "设备 \(device.volumeName) 的 NTFS 文件系统已修复并恢复原挂载模式"
    }

    func rename(_ device: NTFSDevice, to newName: String) async throws -> String {
        try requireCompatibilityBackend()
        try await assertNTFSPartition(device)
        guard DiskSafety.isMountableNode(device.devicePath) else { throw AppError.coded("RENAME_INVALID_PATH") }
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.count > 32 || trimmed.range(of: #"[\\/:*?"<>|]"#, options: .regularExpression) != nil || trimmed.rangeOfCharacter(from: .controlCharacters) != nil {
            throw AppError.coded("RENAME_INVALID_NAME")
        }
        let mounts = await currentMounts()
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
        } catch {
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
        } catch {
            throw AppError.coded("RENAME_LABEL_FAILED:\(error.localizedDescription)")
        }
        // GPT 分区名仅作 diskutil 侧装饰；SIP 常拒绝 gpt label，失败不回滚已写入的 NTFS 卷标。
        await refreshGPTNameBestEffort(device, newName: trimmed, password: &password)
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
        return "设备卷标已从 \(device.volumeName) 更新为 \(trimmed)"
    }

    func format(_ device: NTFSDevice) async throws -> String {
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
        do {
            _ = try await run(["diskutil", "eraseDisk", "ExFAT", volumeName, "GPT", parent], password: &password, refreshKey: "messages.passwordDialog.formatDevice", name: volumeName, timeout: 120)
        } catch {
            throw AppError.coded("FORMAT_ERASE_FAILED:\(error.localizedDescription)")
        }
        clearMarker(device.disk)
        try await Task.sleep(nanoseconds: 500_000_000)
        do {
            _ = try await run(["diskutil", "unmountDisk", "force", parent], password: &password, refreshKey: "messages.passwordDialog.formatDevice", name: volumeName)
        } catch {
            await bestEffortUnmountDisk(parent)
            throw AppError.coded("FORMAT_UNMOUNT_FAILED:\(error.localizedDescription)")
        }
        try await Task.sleep(nanoseconds: 500_000_000)
        guard let dataPath = await gptDataPartition(parent) else {
            await bestEffortUnmountDisk(parent)
            throw AppError.failed("无法确认新建的 NTFS 数据分区，已停止格式化以避免写入错误设备")
        }
        do {
            try await assertPostEraseTarget(parent: parent, dataPath: dataPath)
            _ = try await run([mkntfs, "-Q", "-L", volumeName, dataPath], password: &password, refreshKey: "messages.passwordDialog.formatDevice", name: volumeName, timeout: 120)
        } catch {
            await bestEffortUnmountDisk(parent)
            throw AppError.coded("FORMAT_MKNTFS_FAILED:\(error.localizedDescription)")
        }
        try await Task.sleep(nanoseconds: 500_000_000)
        let remount = await Shell.runQuiet("/usr/sbin/diskutil", ["mountDisk", parent], timeout: 12)
        if !remount.ok {
            await bestEffortUnmountDisk(parent)
            throw AppError.coded("FORMAT_REMOUNT_FAILED:\(remount.text)")
        }
        return "设备 \(volumeName) 已格式化为 GPT NTFS"
    }

    private func validateBackend() throws {
        do {
            try MountBackendPolicy.validate(
                backend,
                systemVersion: NigateSystemVersion(ProcessInfo.processInfo.operatingSystemVersion),
                isFSKitControlPlaneAvailable: MountBackendPolicy.isControlPlaneAvailable
            )
        } catch let error as MountBackendPolicyError {
            switch error {
            case .fsKitRequiresMacOS15_4:
                throw AppError.fsKitRequiresMacOS15_4
            case .fsKitControlPlaneUnavailable:
                throw AppError.fsKitUnavailable
            case .compatibilityBackendNotSelected:
                throw AppError.ntfs3gCompatibilityNotSelected
            }
        }
    }

    private func requireCompatibilityBackend() throws {
        try validateBackend()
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

    private func currentMounts() async -> [MountedVolume] {
        MountTable.parse(await Shell.runQuiet("/sbin/mount", timeout: 3).stdout)
    }

    private func isPresentInMountTable(_ devicePath: String) async -> Bool {
        await currentMounts().contains { $0.devicePath == devicePath }
    }

    private func isMountedReadWrite(_ devicePath: String) async -> Bool {
        MountTable.hasReadWrite(devicePath: devicePath, mounts: await currentMounts())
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
        var lastError: Error?
        for _ in 1...4 {
            let mounts = MountTable.rows(for: device.devicePath, in: await currentMounts())
            if mounts.isEmpty { return }
            do {
                try await unmountOnce(
                    device,
                    mountPoints: mounts.map(\.mountPoint),
                    password: &password,
                    refreshKey: refreshKey
                )
            } catch AppError.incorrectPassword {
                throw AppError.incorrectPassword
            } catch {
                if let app = error as? AppError, case .unmountNotPermitted = app {
                    lastError = app
                    break
                }
                lastError = error
            }
        }
        if await !isPresentInMountTable(device.devicePath) { return }
        if let app = lastError as? AppError, case .unmountNotPermitted = app {
            throw app
        }
        throw VolumeUnmount.finishError(
            sawNotPermitted: VolumeUnmount.classify(lastError?.localizedDescription ?? "") == .notPermitted,
            lastError: lastError,
            fallback: "\(failure): 仍有挂载记录"
        )
    }

    private func unmountOnce(
        _ device: NTFSDevice,
        mountPoints: [String],
        password: inout String,
        refreshKey: String
    ) async throws {
        let points = mountPoints + [device.volume]
        probeRemovableVolumeAccess(points)
        let attempts = VolumeUnmount.attempts(devicePath: device.devicePath, mountPoints: points)
        guard !attempts.isEmpty else { throw AppError.invalidPath }
        var lastError: Error?
        var sawNotPermitted = false
        for attempt in attempts {
            if await !isPresentInMountTable(device.devicePath) { return }
            do {
                try await performUnmount(attempt, password: &password, refreshKey: refreshKey, name: device.volumeName)
            } catch AppError.incorrectPassword {
                throw AppError.incorrectPassword
            } catch {
                let issue = VolumeUnmount.classify(error.localizedDescription)
                if issue == .alreadyUnmounted {
                    if await !isPresentInMountTable(device.devicePath) { return }
                    continue
                }
                if issue == .notPermitted { sawNotPermitted = true }
                lastError = error
            }
        }
        if await !isPresentInMountTable(device.devicePath) { return }
        throw VolumeUnmount.finishError(
            sawNotPermitted: sawNotPermitted,
            lastError: lastError,
            fallback: "仍有挂载记录"
        )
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
        let result = await Shell.runQuiet(attempt.executable, attempt.arguments, timeout: 8)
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
        guard await isPresentInMountTable(device.devicePath) else { return }
        try await unmountUntilGone(device, password: &password, refreshKey: refreshKey, failure: failure)
    }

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
            if await isMountedReadWrite(device.devicePath) { return true }
            let mountPoint = VolumeMountPoint.allocate(for: device, mounts: await currentMounts())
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
            } catch AppError.timeout(_) {
                throw AppError.timeout("挂载操作超时（10秒），操作已取消以防止卡死。可能的原因：1) 文件系统处于脏状态（如果该 NTFS 设备之前在 Windows 电脑上使用过，且 Windows 启用了快速启动功能，请将设备插回 Windows 电脑并完全关闭后再试）；2) 设备被其他程序占用；3) 系统权限问题。")
            } catch {
                lastError = NTFSMountIssue.mapped(error)
                if await isMountedReadWrite(device.devicePath) { return true }
                if !recovered, NTFSMountIssue.isUnclean(error) {
                    recovered = true
                    used.removeAll()
                    do {
                        try await recoverDirtyVolume(device, password: &password)
                    } catch {
                        throw NTFSMountIssue.mapped(error)
                    }
                }
            }
        }
        if await isMountedReadWrite(device.devicePath) { return true }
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
            name: device.volumeName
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
            timeout: 10,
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
        if MountTable.isReadOnlyOnly(devicePath: device.devicePath, mounts: await currentMounts()) {
            return
        }
        if MountTable.hasReadWrite(devicePath: device.devicePath, mounts: await currentMounts()) {
            try await unmountUntilGone(
                device,
                password: &password,
                refreshKey: refreshKey,
                failure: "卸载失败，无法还原只读模式"
            )
        }
        let mountPoint = VolumeMountPoint.allocate(for: device, mounts: await currentMounts())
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
        } catch {
            do {
                _ = try await run(
                    ["mount", "-t", "ntfs", "-o", "rdonly", device.devicePath, mountPoint],
                    password: &password,
                    refreshKey: refreshKey,
                    name: device.volumeName
                )
            } catch {
                let fallback = await Shell.runQuiet(
                    "/usr/sbin/diskutil",
                    ["mount", "readOnly", "-mountPoint", mountPoint, device.devicePath],
                    timeout: 8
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
        let mounts = await Shell.runQuiet("/sbin/mount", timeout: 3)
        guard mounts.ok,
              MountTable.isReadOnlyOnly(devicePath: devicePath, mounts: MountTable.parse(mounts.stdout)) else {
            throw AppError.failed("系统已挂载但未进入只读模式（可能被 FSKit 以读写挂上），操作已停止")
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
        } catch {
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
        } catch {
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
            AdminPassword.forget()
            password = try await askPassword(refreshKey, ["name": name])
            return try await Privilege.sudo(args, password: password, timeout: timeout, extraEnv: extraEnv)
        }
    }

    private func ntfsfixPath() async throws -> String {
        if let path = PathLookup.sibling(of: await PathLookup.ntfs3g(), named: "ntfsfix") { return path }
        throw AppError.missingTool("ntfsfix not found. Install ntfs-3g-mac before repairing an NTFS volume.")
    }

    /// 尝试同步 GPT 分区名。失败可忽略：用户可见卷名来自 NTFS 卷标 / 挂载 volname。
    private func refreshGPTNameBestEffort(_ device: NTFSDevice, newName: String, password: inout String) async {
        let parent = DiskSafety.parentDiskPath(device.devicePath)
        guard parent != device.devicePath else { return }
        guard let index = DiskSafety.partitionIndex(device.disk) else { return }
        // 不 force unmount 整盘：只写 GPT 名，避免拖垮同盘其他分区。
        let raw = parent.replacingOccurrences(of: "/dev/disk", with: "/dev/rdisk")
        _ = try? await run(
            ["gpt", "label", "-f", "-i", index, "-l", newName, raw],
            password: &password,
            refreshKey: "messages.passwordDialog.renameDevice",
            name: device.volumeName
        )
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
            } catch {
                lastError = error
                // 内核/diskutil 在写盘工具后偶发短暂不可用，退避重试。
                if attempt < 3 {
                    try await Task.sleep(nanoseconds: UInt64(attempt) * 700_000_000)
                    try await assertDeviceNodePresent(device)
                }
            }
        }
        throw lastError ?? AppError.failed("重新挂载失败")
    }

    /// 仅校验设备节点仍指向同一 identifier（可选 UUID），用于写盘后的 remount。
    private func assertDeviceNodePresent(_ device: NTFSDevice) async throws {
        guard DiskSafety.isMountableNode(device.devicePath),
              device.devicePath == "/dev/\(device.disk)" else {
            throw AppError.invalidPath
        }
        let result = await Shell.runQuiet("/usr/sbin/diskutil", ["info", device.devicePath], timeout: 5)
        guard result.ok,
              let identifier = DiskSafety.field(result.stdout, "Device Identifier"),
              identifier == device.disk else {
            throw AppError.failed("设备已断开或分区路径已变化，操作已停止")
        }
        guard DiskSafety.knownUUIDsMatch(device, info: result.stdout) else {
            throw AppError.failed("设备已断开或分区路径已变化，操作已停止")
        }
    }

    private func assertNTFSPartitionForMount(_ device: NTFSDevice, passwordOverride: String?) async throws -> String? {
        guard DiskSafety.isMountableNode(device.devicePath),
              device.devicePath == "/dev/\(device.disk)" else {
            throw AppError.invalidPath
        }
        let info = await Shell.runQuiet("/usr/sbin/diskutil", ["info", device.devicePath], timeout: 5)
        guard info.ok,
              DiskSafety.field(info.stdout, "Device Identifier") == device.disk,
              DiskSafety.knownUUIDsMatch(device, info: info.stdout) else {
            throw AppError.failed("设备信息已变化或不是 NTFS 分区，操作已停止")
        }
        if DiskSafety.isNTFSFilesystem(info.stdout) || DiskSafety.isNTFSVolumeInfo(info.stdout) {
            return passwordOverride
        }
        guard DiskSafety.requiresUnmountedNTFSProbe(device, devicePath: device.devicePath, info: info.stdout) else {
            try await assertNTFSPartition(device)
            return passwordOverride
        }
        guard let probe = PathLookup.sibling(of: await PathLookup.ntfs3g(), named: "ntfs-3g.probe") else {
            throw AppError.failed("无法确认已卸载分区的 NTFS 身份，缺少 ntfs-3g.probe")
        }
        var password: String
        if let passwordOverride {
            password = passwordOverride
        } else {
            password = try await askPassword(
                "messages.passwordDialog.mountDevice",
                ["name": device.volumeName]
            )
        }
        let result: ShellResult
        do {
            result = try await Privilege.sudo([probe, "--readonly", device.devicePath], password: password, timeout: 8)
        } catch AppError.incorrectPassword {
            AdminPassword.forget()
            password = try await askPassword("messages.passwordDialog.mountDevice", ["name": device.volumeName])
            result = try await Privilege.sudo([probe, "--readonly", device.devicePath], password: password, timeout: 8)
        }
        guard result.ok else {
            throw AppError.failed("NTFS 只读探测未通过，已停止挂载：\(result.text)")
        }
        return password
    }

    private func assertNTFSPartition(_ device: NTFSDevice) async throws {
        guard DiskSafety.isMountableNode(device.devicePath),
              device.devicePath == "/dev/\(device.disk)" else {
            throw AppError.invalidPath
        }
        let result = await Shell.runQuiet("/usr/sbin/diskutil", ["info", device.devicePath], timeout: 5)
        guard result.ok,
              let identifier = DiskSafety.field(result.stdout, "Device Identifier"),
              identifier == device.disk else {
            throw AppError.failed("设备信息已变化或不是 NTFS 分区，操作已停止")
        }
        guard DiskSafety.knownUUIDsMatch(device, info: result.stdout) else {
            throw AppError.failed("设备信息已变化或不是 NTFS 分区，操作已停止")
        }
        // 仅接受 diskutil 的实际文件系统字段；分区表类型不等于文件系统类型。
        if DiskSafety.isNTFSFilesystem(result.stdout) || DiskSafety.isNTFSVolumeInfo(result.stdout) {
            return
        }
        if DiskSafety.isSameKnownVolume(device, devicePath: device.devicePath, info: result.stdout) {
            return
        }

        guard DiskSafety.field(result.stdout, "Mounted")?.caseInsensitiveCompare("Yes") == .orderedSame,
              let mountPoint = DiskSafety.field(result.stdout, "Mount Point"),
              !mountPoint.isEmpty,
              mountPoint != "Not applicable",
              mountPoint != "none" else {
            throw AppError.failed("设备信息已变化或不是 NTFS 分区，操作已停止")
        }
        let mounts = await Shell.runQuiet("/sbin/mount", timeout: 3)
        guard mounts.ok else {
            throw AppError.failed("设备信息已变化或不是 NTFS 分区，操作已停止")
        }
        // 原生 xntfs，或已确认的 macfuse/ntfs-3g 挂载事实
        if DiskSafety.isMountedXNTFSFilesystem(
            mounts.stdout,
            devicePath: device.devicePath,
            mountPoint: mountPoint
        ) || DiskSafety.isConfirmedNTFSFuseMount(
            mounts.stdout,
            deviceInfo: result.stdout,
            devicePath: device.devicePath,
            mountPoint: mountPoint
        ) {
            return
        }
        throw AppError.failed("设备信息已变化或不是 NTFS 分区，操作已停止")
    }

    private func assertFormattable(_ parent: String, partition: NTFSDevice) async throws {
        let parentResult = await Shell.runQuiet("/usr/sbin/diskutil", ["info", parent], timeout: 5)
        let partitionResult = await Shell.runQuiet("/usr/sbin/diskutil", ["info", partition.devicePath], timeout: 5)
        let bootResult = await Shell.runQuiet("/usr/sbin/diskutil", ["info", "/"], timeout: 5)
        let listResult = await Shell.runQuiet("/usr/sbin/diskutil", ["list", parent], timeout: 5)
        guard parentResult.ok, partitionResult.ok, bootResult.ok, listResult.ok,
              !parentResult.stdout.isEmpty, !partitionResult.stdout.isEmpty, !bootResult.stdout.isEmpty,
              DiskSafety.field(partitionResult.stdout, "Device Identifier") == partition.disk,
              DiskSafety.hasMatchingFormatIdentity(partition, info: partitionResult.stdout),
              DiskSafety.canFormat(fromListTags: DiskSafety.parentDiskTags(from: listResult.stdout)[DiskSafety.parentDiskId(parent)]) else {
            throw AppError.formatNotAllowed
        }
        let bootId = DiskSafety.bootWholeDiskId(fromBootInfo: bootResult.stdout)
        guard DiskSafety.isExternalFormattable(
            parentInfo: parentResult.stdout,
            bootWholeDiskId: bootId,
            parentDiskId: DiskSafety.parentDiskId(parent)
        ) else {
            throw AppError.formatNotAllowed
        }
    }

    private func assertPostEraseTarget(parent: String, dataPath: String) async throws {
        guard DiskSafety.isWholeDisk(parent),
              DiskSafety.isPartition(dataPath),
              DiskSafety.parentDiskPath(dataPath) == parent else {
            throw AppError.formatNotAllowed
        }
        let parentInfo = await Shell.runQuiet("/usr/sbin/diskutil", ["info", parent], timeout: 5)
        let dataInfo = await Shell.runQuiet("/usr/sbin/diskutil", ["info", dataPath], timeout: 5)
        let bootInfo = await Shell.runQuiet("/usr/sbin/diskutil", ["info", "/"], timeout: 5)
        let list = await Shell.runQuiet("/usr/sbin/diskutil", ["list", parent], timeout: 5)
        let parentID = DiskSafety.parentDiskId(parent)
        let dataID = dataPath.replacingOccurrences(of: "/dev/", with: "")
        let bootID = DiskSafety.bootWholeDiskId(fromBootInfo: bootInfo.stdout)
        guard parentInfo.ok, dataInfo.ok, bootInfo.ok, list.ok,
              DiskSafety.canFormat(fromListTags: DiskSafety.parentDiskTags(from: list.stdout)[parentID]),
              DiskSafety.isExternalFormattable(parentInfo: parentInfo.stdout, bootWholeDiskId: bootID, parentDiskId: parentID),
              DiskSafety.field(dataInfo.stdout, "Device Identifier") == dataID,
              DiskSafety.field(dataInfo.stdout, "Whole")?.caseInsensitiveCompare("No") == .orderedSame,
              dataInfo.stdout.localizedCaseInsensitiveContains("exfat") else {
            throw AppError.formatNotAllowed
        }
    }

    private func bestEffortUnmountDisk(_ parent: String) async {
        guard DiskSafety.isWholeDisk(parent) else { return }
        _ = await Shell.runQuiet("/usr/sbin/diskutil", ["unmountDisk", "force", parent], timeout: 8)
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
