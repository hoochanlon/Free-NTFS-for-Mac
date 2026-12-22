import Foundation

extension NTFSDevice {
    var confirmationName: String {
        let name = volumeName.split(whereSeparator: \.isNewline).joined(separator: " ")
        return name.isEmpty ? disk : name
    }

    var confirmationRow: String {
        let name = confirmationName
        return name == disk ? "• \(disk)" : "• \(name) (\(disk))"
    }

    var ejectConfirmationMessage: String {
        let warning = L10n.t(
            diskLayout?.isMixed == true ? "devices.ejectConfirmNoteMixed" : "devices.ejectConfirmNote"
        )
        return warning + "\n\n" + L10n.t("devices.ejectDataPartitions")
    }

    var formatConfirmationMessage: String {
        let name = ["name": confirmationName]
        guard let layout = diskLayout, layout.isMixed else {
            return L10n.t("devices.formatConfirmNote", name)
        }
        // 完整分区清单在下方滚动显示，避免重复列举把警告正文撑高。
        let partitions = layout.nonNTFS
        let preview = partitions.prefix(4)
        var others = preview.map { "\($0.displayName) (\($0.filesystemLabel))" }
            .joined(separator: " · ")
        if partitions.count > preview.count {
            others += " · +\(partitions.count - preview.count)"
        }
        return L10n.t("devices.formatConfirmNoteMixed", name.merging(["others": others]) { _, last in last })
    }

    func wholeDiskVolumeRows(in devices: [NTFSDevice]) -> [String] {
        // 推出和格式化都作用于整盘。选中的卷放在首行；有清单时带上文件系统。
        let layout = diskLayout ?? devices.first { $0.parentDisk == parentDisk }?.diskLayout
        if let layout, !layout.partitions.isEmpty {
            let selected = layout.partitions.filter { $0.disk == disk }
            let rest = layout.partitions.filter { $0.disk != disk }
            return (selected + rest).map { $0.confirmationRow() }
        }
        let siblings = devices.filter { $0.parentDisk == parentDisk && $0.disk != disk }
        return [confirmationRow] + siblings.map(\.confirmationRow)
    }
}

extension DeviceAction {
    func localizedTitle(for device: NTFSDevice) -> String {
        switch self {
        case .mount: L10n.t(device.needsMount ? "devices.mountDevice" : "devices.mount")
        case .unmount: L10n.t("devices.unmount")
        case .restore: L10n.t("devices.restoreReadOnly")
        case .repair: L10n.t("devices.repair")
        case .rename: L10n.t("devices.rename")
        case .format: L10n.t("devices.format")
        case .eject: L10n.t("devices.eject")
        }
    }
}

/// 操作开始时固定目标。显示名可能重复或在操作后变化，不能用作去重依据。
struct DeviceNotice {
    struct Key: Hashable {
        enum Phase: Hashable {
            case progress, cancelled, success(renamedTo: String?), summary(succeeded: Int, cancelled: Int)
            case disconnected(disk: String)
        }
        let action: DeviceAction
        let identities: Set<String>
        let phase: Phase
    }

    struct Result: Equatable {
        let text: String
        let key: Key
        let isBatch: Bool
    }

    let action: DeviceAction
    let title: String
    private let targets: [DeviceNoticeTarget]
    var names: [String] { targets.map(\.name) }
    let identities: Set<String>
    let isBatch: Bool

    init(_ action: DeviceAction, on device: NTFSDevice, devices: [NTFSDevice]) {
        self.action = action
        title = action.localizedTitle(for: device)
        targets = [DeviceNoticeTarget(device, in: devices)]
        identities = [device.identity]
        isBatch = false
    }

    init(batch action: DeviceAction, title: String, targets: [NTFSDevice]) {
        self.action = action
        self.title = title
        self.targets = targets.map { DeviceNoticeTarget($0, in: targets) }
        identities = Set(targets.map(\.identity))
        isBatch = true
    }

    func key(_ phase: Key.Phase) -> Key {
        Key(action: action, identities: identities, phase: phase)
    }

    private var list: String { names.joined(separator: L10n.t("messages.nameListSeparator")) }

    var cancellation: Result {
        let message = L10n.t("messages.cancelled", ["action": title])
        return Result(text: message + (isBatch ? "\n" : " · ") + list, key: key(.cancelled), isBatch: isBatch)
    }

    func success(_ message: DeviceActionSuccess, on device: NTFSDevice, renamedTo: String? = nil) -> Result {
        var params = message.params
        // 格式化可能写入清理后的新卷标，其他操作沿用开始时记录的显示名。
        if let label = params["name"], label != device.volumeName {
            params["name"] = targets[0].path(to: label)
        } else {
            params["name"] = targets[0].name
        }
        return Result(text: L10n.t(message.key, params), key: key(.success(renamedTo: renamedTo)), isBatch: false)
    }

    /// 同一物理盘只发一条提示，父盘号不必在每个卷名前重复。
    static func disconnected(_ volumes: [NTFSDevice], in devices: [NTFSDevice]) -> Result? {
        guard let first = volumes.first else { return nil }
        let parent = first.parentDisk
        let context = volumes + devices.filter { $0.parentDisk != parent }
        let targets = volumes.map { DeviceNoticeTarget($0, in: context) }
        let labels = targets.map(\.label).joined(separator: L10n.t("messages.nameListSeparator"))
        let name = targets[0].path(to: labels)
        let key = Key(action: .eject, identities: Set(volumes.map(\.identity)),
                      phase: .disconnected(disk: parent))
        return Result(text: L10n.t("messages.deviceDisconnected", ["name": name]), key: key, isBatch: false)
    }

    var progress: String { "\(title) · \(targets.count)\n\(list)" }

    func summary(succeeded: Int, cancelled: Int) -> Result {
        if cancelled == targets.count { return cancellation }
        let status = succeeded == targets.count ? "✓" : "⚠︎"
        return Result(text: "\(title) · \(status) \(succeeded)/\(targets.count)\n\(list)",
                      key: key(.summary(succeeded: succeeded, cancelled: cancelled)), isBatch: true)
    }
}

private struct DeviceNoticeTarget {
    let parent: String?
    let label: String

    init(_ device: NTFSDevice, in devices: [NTFSDevice]) {
        let disk = device.disk
        let parentDisk = device.parentDisk
        // 批量操作可能只选中同盘的一个卷，整盘清单还包含未选中的卷和非 NTFS 数据分区。
        let hasSibling = device.diskLayout?.partitions.contains { $0.disk != disk } == true
            || devices.contains { $0.disk != disk && $0.parentDisk == parentDisk }
        parent = hasSibling && !parentDisk.isEmpty ? parentDisk : nil

        let name = device.confirmationName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, name != disk else { label = disk; return }
        let duplicate = devices.contains {
            $0.disk != disk && $0.confirmationName.trimmingCharacters(in: .whitespaces) == name
        }
        label = duplicate ? "\(name) (\(disk))" : name
    }

    var name: String { path(to: label) }

    func path(to label: String) -> String {
        guard let parent, label != parent else { return label }
        return "\(parent) › \(label)"
    }
}

extension NTFSDevice {
    func noticeName(in devices: [NTFSDevice]) -> String {
        DeviceNoticeTarget(self, in: devices).name
    }
}

extension WindowConfirm {
    init(batch: DeviceBatch, title: String, symbol: String, action: @escaping @MainActor () -> Void) {
        self.init(
            title: title,
            message: L10n.t("devices.batchConfirm.\(batch.action.rawValue)", ["count": String(batch.targets.count)]),
            volumeRows: batch.targets.map(\.confirmationRow),
            symbol: symbol,
            critical: batch.action == .unmount || batch.action == .eject,
            confirmTitle: L10n.t("dialog.confirm"),
            cancellationNotice: DeviceNotice(batch: batch.action, title: title, targets: batch.targets),
            deviceAction: batch.action,
            action: action
        )
    }
}

extension AppModel {
    func perform(_ action: DeviceAction, on device: NTFSDevice, extra: String? = nil, confirmed: Bool = false) {
        startDeviceAction(action, confirmed: confirmed) { owner in
            await self.run(action, device, extra: extra, owner: owner)
        }
    }

    // 在启动异步校验前接管弹窗的操作环。校验未通过、目标消失等早退路径也要释放。
    func startDeviceAction(
        _ action: DeviceAction, confirmed: Bool, work: @escaping @MainActor (UUID) async -> Void
    ) {
        let owner = UUID()
        if confirmed { beginInteractiveAction(action, owner: owner) }
        Task {
            defer { endInteractiveAction(owner: owner) }
            await work(owner)
        }
    }

    func runBatch(_ action: DeviceAction, title: String, symbol: String) {
        guard windowConfirm == nil, passwordSheet == nil,
              let batch = DeviceBatch(action, devices: devices) else { return }
        let needsConfirmation = batch.requiresConfirmation(enabled: settings.confirmBatchActions)
        let start: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            self.startDeviceAction(action, confirmed: needsConfirmation) { owner in
                await self.executeBatch(batch, title: title, owner: owner)
            }
        }
        if needsConfirmation {
            presentWindowConfirm(WindowConfirm(batch: batch, title: title, symbol: symbol, action: start))
        } else {
            start()
        }
    }

    /// 同一批的标题、范围在开始时固定，避免每完成一个卷就重排一次灵动岛。
    struct BatchNotice {
        let id: UUID
        let notice: DeviceNotice
    }

    private func executeBatch(_ batch: DeviceBatch, title: String, owner: UUID) async {
        guard quitPhase == .idle else { return }
        guard let targets = batch.validatedTargets(in: devices) else {
            alert = AppAlert(title: title, message: L10n.t("devices.batchConfirm.changed"), kind: .warning)
            return
        }
        // 全推出按实际执行的物理磁盘计数，而不是按分区计数。
        let notice = BatchNotice(id: owner, notice: DeviceNotice(batch: batch.action, title: title, targets: targets))
        defer {
            if batch.action == .eject { finishEjectBatch(owner) }
            islandBatches.removeAll { $0.id == owner }
        }
        var succeeded = 0
        var cancelled = 0
        for index in targets.indices {
            let outcome = await run(
                batch.action, targets[index], remaining: targets[(index + 1)...], owner: owner, batch: notice
            )
            switch outcome {
            case .succeeded: succeeded += 1
            case .cancelled: cancelled += 1
            case .failed, .skipped: break
            }
        }
        publishBatchResult(notice.notice, succeeded: succeeded, cancelled: cancelled)
    }

    func publishBatchResult(_ notice: DeviceNotice, succeeded: Int, cancelled: Int) {
        guard cancelled != notice.names.count || settings.dynamicIslandCancellationHints else { return }
        publishDeviceResult(notice.summary(succeeded: succeeded, cancelled: cancelled))
    }

    enum DeviceActionOutcome { case succeeded, cancelled, failed, skipped }

    @discardableResult
    func run(
        _ action: DeviceAction, _ device: NTFSDevice, extra: String? = nil,
        remaining: ArraySlice<NTFSDevice> = [], owner: UUID? = nil, batch: BatchNotice? = nil
    ) async -> DeviceActionOutcome {
        guard let device = await readyDevice(device, for: action) else { return .skipped }
        // 自动挂载逐卷调用 run；用户确认的批量操作则跨卷共用一个标识。
        let ringOwner = owner ?? UUID()
        let busyKey = markBusy(device, for: action)
        transitions.pin(device, for: action)
        defer { transitions.scheduleRelease(device.devicePath) }

        let progress = deviceExecutionChanged(action, on: device, remaining: remaining)
        let service = MountService(
            backend: settings.mountBackend,
            executionChanged: { [weak self] executing in
                // 首次真正执行才上屏，卷间刷新和再次授权不收起。其他进度显示仍逐卷更新。
                if executing, let self, let batch, !self.islandBatches.contains(where: { $0.id == batch.id }) {
                    self.islandBatches.append(batch)
                }
                progress(executing)
            }
        ) { [weak self] key, params in
            guard let self else { throw AppError.cancelled }
            return try await self.askPassword(key, params, for: action, owner: ringOwner)
        }
        let notice = DeviceNotice(action, on: device, devices: devices)
        func finishOperation(_ result: DeviceActionSuccess? = nil) {
            service.executionChanged(false)
            if let result, batch == nil {
                publishDeviceResult(notice.success(result, on: device, renamedTo: action == .rename ? extra : nil))
            }
            if action == .eject {
                finishEjection(on: device.parentDisk, succeeded: result != nil, batch: batch?.id)
            }
            clearBusy(busyKey)
            if owner == nil || remaining.isEmpty { endInteractiveAction(owner: ringOwner) }
        }
        do {
            let result = try await execute(action, on: device, extra: extra, service: service)
            // 格式化会重建分区，读回新卷前保持整盘占用和进度。其他操作仍立即解锁。
            if action != .format { finishOperation(result) }
            applyOptimisticDeviceState(action, device, renamedTo: action == .rename ? extra : nil)
            let skipAuto = action == .restore || action == .repair
            await refreshDevicesAfterAction(action, device: device, applyAutoMount: !skipAuto) {
                if action == .format { finishOperation(result) }
            }
            return .succeeded
        } catch AppError.cancelled {
            finishOperation()
            transitions.dropPin(device.devicePath)
            if batch == nil { showCancelledAction(notice) }
            await refreshDevices(applyAutoMount: false)
            return .cancelled
        } catch {
            finishOperation()
            transitions.dropPin(device.devicePath)
            alert = AppAlert(title: L10n.t("dialog.error"), message: deviceErrorMessage(error), kind: .error)
            // 单个分区失败后仍允许同盘其他分区继续自动转读写。
            await refreshDevices(applyAutoMount: action == .mount)
            return .failed
        }
    }

    func deviceExecutionChanged(
        _ action: DeviceAction, on device: NTFSDevice, remaining: ArraySlice<NTFSDevice> = []
    ) -> @MainActor (Bool) -> Void {
        let progress = executionProgress(action, on: device, remaining: remaining)
        guard action == .repair else { return progress }
        // 只有服务完成授权、首次开始修复才固定只读；等待或取消密码不改变偏好。
        var didStart = false
        return { [weak self] executing in
            if executing && !didStart {
                didStart = true
                self?.keepReadOnly(device)
            }
            progress(executing)
        }
    }

    private func keepReadOnly(_ device: NTFSDevice) {
        AutoMount.markManualReadOnly(device, settings: &settings)
        autoMount.deferMounting(device)
        persist()
    }

    private func execute(
        _ action: DeviceAction, on device: NTFSDevice, extra: String?, service: MountService
    ) async throws -> DeviceActionSuccess {
        switch action {
        case .mount:
            AutoMount.clearManualReadOnly(device, settings: &settings)
            persist()
            return try await service.mount(device)
        case .unmount:
            return try await service.unmount(device)
        case .restore:
            keepReadOnly(device)
            return try await service.restore(device)
        case .repair:
            return try await service.repair(device)
        case .rename:
            return try await service.rename(device, to: extra ?? device.volumeName)
        case .format:
            return try await service.format(device)
        case .eject:
            return try await service.eject(device)
        }
    }

    // 退场中的旧视图和已排队的确认不能操作断开的卷，也不能把操作转给复用盘号的新卷。
    func currentDevice(matching original: NTFSDevice) -> NTFSDevice? {
        guard let live = devices.first(where: { $0.devicePath == original.devicePath }) else { return nil }
        if let uuid = original.volumeUuid, !uuid.isEmpty, uuid != live.volumeUuid { return nil }
        if let uuid = original.partitionUuid, !uuid.isEmpty, uuid != live.partitionUuid { return nil }
        if let identity = original.formatIdentity, identity != live.formatIdentity { return nil }
        if !original.hasStableFormatIdentity, original.volumeName != live.volumeName { return nil }
        return live
    }

    /// 批量还原、卸载和推出需要等前一个动作结束，再按最新的设备状态决定是否继续。
    private func readyDevice(_ original: NTFSDevice, for action: DeviceAction) async -> NTFSDevice? {
        if isDeviceBusy(original) {
            switch action {
            case .restore, .unmount, .eject:
                guard await waitUntilFree(original) else { return nil }
            default:
                return nil
            }
        }
        guard let live = currentDevice(matching: original) else { return nil }
        // 自动挂载或前一个操作可能已经使该分区进入目标状态。
        switch action {
        case .mount where live.isReadWrite, .restore where !live.isReadWrite, .unmount where live.needsMount:
            return nil
        case .mount, .restore, .unmount, .eject:
            return live
        default:
            return original
        }
    }

    private func waitUntilFree(_ device: NTFSDevice, tries: Int = 200) async -> Bool {
        var waited = 0
        while isDeviceBusy(device), waited < tries {
            try? await Task.sleep(nanoseconds: 150_000_000)
            waited += 1
        }
        return !isDeviceBusy(device)
    }

    private func deviceErrorMessage(_ error: Error) -> String {
        if NTFSMountIssue.isUnclean(error) {
            return L10n.t("messages.mountUnclean")
        }
        if let app = error as? AppError, case .unmountNotPermitted = app {
            return L10n.t("messages.unmountNotPermitted")
        }
        // 旧路径仍可能抛 AppError.failed("umount: ... Operation not permitted")。
        if VolumeUnmount.classify(error.localizedDescription) == .notPermitted {
            return L10n.t("messages.unmountNotPermitted")
        }
        guard let app = error as? AppError, let code = app.code else { return error.localizedDescription }
        let detailMessages = [
            ("REPAIR_UNMOUNT_FAILED:", "messages.repairUnmountFailed"),
            ("REPAIR_FILESYSTEM_FAILED:", "messages.repairFilesystemFailed"),
            ("REPAIR_REMOUNT_FAILED:", "messages.repairRemountFailed"),
            ("RENAME_UNMOUNT_FAILED:", "messages.renameUnmountFailed"),
            ("RENAME_REMOUNT_FAILED:", "messages.renameRemountFailed")
        ]
        for (prefix, key) in detailMessages where code.hasPrefix(prefix) {
            return L10n.t(key, ["error": String(code.dropFirst(prefix.count))])
        }
        if code.hasPrefix("RENAME_LABEL_FAILED:") {
            // 脏卷导致写标失败时，引导用户在 Windows 上进行磁盘检查。
            return L10n.t("messages.renameFailedNeedChkdsk")
        }
        switch code {
        case "RENAME_INVALID_NAME": return L10n.t("messages.renameInvalidName")
        case "RENAME_TOOL_MISSING": return L10n.t("messages.renameToolMissing")
        case "FORMAT_NOT_ALLOWED": return L10n.t("messages.formatNotAllowed")
        case "FORMAT_TOOL_MISSING": return L10n.t("messages.formatToolMissing")
        default: return code
        }
    }
}
