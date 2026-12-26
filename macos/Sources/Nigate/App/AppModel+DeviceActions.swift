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
            case progress, cancelled, success(renamedTo: String?)
            case summary(succeeded: Int, cancelled: Int, hasFailure: Bool = false)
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

        var isError: Bool {
            if case .summary(_, _, let hasFailure) = key.phase { return hasFailure }
            return false
        }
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

    private var list: String {
        let separator = L10n.t("messages.nameListSeparator")
        // 同盘多卷只显示一次父盘号，同名卷仍保留各自的分区号。
        if let first = targets.first, first.parent != nil, targets.allSatisfy({ $0.parent == first.parent }) {
            return first.path(to: targets.map(\.label).joined(separator: separator))
        }
        return names.joined(separator: separator)
    }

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

    func summary(succeeded: Int, cancelled: Int, skipped: Int = 0) -> Result {
        if cancelled == targets.count { return cancellation }
        let status = succeeded == targets.count ? "✓" : "⚠︎"
        let hasFailure = succeeded + cancelled + skipped < targets.count
        return Result(text: "\(title) · \(status) \(succeeded)/\(targets.count)\n\(list)",
                      key: key(.summary(succeeded: succeeded, cancelled: cancelled, hasFailure: hasFailure)), isBatch: true)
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
        guard currentDevice(matching: device) != nil else { return }
        startDeviceAction(action, confirmed: confirmed, targets: [device]) { owner in
            await self.runLocked(action, device, extra: extra, owner: owner)
        }
    }

    // 在启动异步校验前接管弹窗的操作环。校验未通过、目标消失等早退路径也要释放。
    func startDeviceAction(
        _ action: DeviceAction, confirmed: Bool, targets: [NTFSDevice],
        work: @escaping @MainActor (UUID) async -> Void
    ) {
        guard acceptsDeviceInput, !targets.isEmpty,
              !targets.contains(where: { conflicts(action, on: $0) }) else { return }
        let owner = UUID()
        deviceReservations[owner] = Set(targets.map(action.busyKey))
        if confirmed { beginInteractiveAction(action, owner: owner) }
        Task {
            // 等当前扫描发布后再复核目标；批量的确认范围校验和逐卷执行共用一次访问。
            await scanQueue.withAccess {
                guard self.quitPhase == .idle, !Task.isCancelled else { return }
                // 等待期间上一次探测失败，必须先取得可信状态，再复核预留目标。
                if self.scanQueue.lastReadFailed {
                    await self.scanDevicesLocked(background: false)
                    guard !self.scanQueue.lastReadFailed else { return }
                }
                await work(owner)
            }
            deviceReservations.removeValue(forKey: owner)
            endInteractiveAction(owner: owner)
            // 整批释放后再处理插盘请求，不能在两个卷之间插入自动挂载或等待其密码。
            await resumeDeviceRefresh(applyAutoMount: false)
        }
    }

    func runBatch(_ action: DeviceAction, title: String, symbol: String) {
        guard canStartBatch(action), let batch = DeviceBatch(action, devices: devices) else { return }
        let needsConfirmation = batch.requiresConfirmation(enabled: settings.confirmBatchActions)
        let start: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            self.startDeviceAction(action, confirmed: needsConfirmation, targets: batch.targets) { owner in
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
        var skipped = 0
        for index in targets.indices {
            let outcome = await runLocked(
                batch.action, targets[index], remaining: targets[(index + 1)...], owner: owner, batch: notice
            )
            // 取消整批的系统认证后，不要对后面的每个卷重复弹出认证窗口。
            if settings.authorizationMode == .system, outcome == .cancelled {
                cancelled += targets.count - index
                break
            }
            switch outcome {
            case .succeeded: succeeded += 1
            case .cancelled: cancelled += 1
            case .skipped: skipped += 1
            case .failed: break
            }
        }
        publishBatchResult(notice.notice, succeeded: succeeded, cancelled: cancelled, skipped: skipped)
    }

    func publishBatchResult(_ notice: DeviceNotice, succeeded: Int, cancelled: Int, skipped: Int = 0) {
        guard cancelled != notice.names.count || settings.dynamicIslandCancellationHints else { return }
        publishDeviceResult(notice.summary(succeeded: succeeded, cancelled: cancelled, skipped: skipped))
    }

    enum DeviceActionOutcome { case succeeded, cancelled, failed, skipped }

    // 自动挂载只占用当前卷，卷间优先让已预留的手动任务接手。
    func runAutomaticMount(
        _ device: NTFSDevice, remaining: ArraySlice<NTFSDevice>, batch: BatchNotice?
    ) async -> DeviceActionOutcome {
        var outcome = DeviceActionOutcome.skipped
        await scanQueue.withAccess {
            outcome = await self.runLocked(.mount, device, remaining: remaining, owner: nil, batch: batch)
        }
        await resumeDeviceRefresh(applyAutoMount: false)
        return outcome
    }

    @discardableResult
    private func runLocked(
        _ action: DeviceAction, _ original: NTFSDevice, extra: String? = nil,
        remaining: ArraySlice<NTFSDevice> = [], owner: UUID?, batch: BatchNotice? = nil
    ) async -> DeviceActionOutcome {
        guard let device = readyDevice(original, for: action, owner: owner) else { return .skipped }
        let ringOwner = owner ?? UUID()
        if owner != nil { autoMount.recordManualAction(action, on: device, devices: devices) }
        let busyKey = markBusy(device, for: action)
        transitions.pin(device, for: action)
        defer {
            transitions.scheduleRelease(device.devicePath)
            // 乐观更新和回读完成前不能重开文件监听，也不能让另一入口抢先操作。
            clearBusy(busyKey)
        }

        let service = MountService(
            backend: settings.mountBackend,
            executionChanged: deviceExecutionChanged(action, on: device, remaining: remaining, batch: batch),
            rejectPassword: { [weak self] in
                guard let self else { throw AppError.cancelled }
                try await self.forgetPassword()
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
            if owner == nil || remaining.isEmpty { endInteractiveAction(owner: ringOwner) }
        }
        do {
            let result = try await execute(action, on: device, extra: extra, service: service)
            // 格式化需保持进度到新卷回读完成，其他操作先发布结果，但不提前解锁。
            if action != .format { finishOperation(result) }
            applyOptimisticDeviceState(action, device, renamedTo: action == .rename ? extra : nil)
            await refreshDevicesAfterAction(action, device: device) {
                if action == .format { finishOperation(result) }
            }
            if action != .restore && action != .repair { scanQueue.requestAutoMount() }
            return .succeeded
        } catch AppError.cancelled {
            finishOperation()
            transitions.dropPin(device.devicePath)
            if batch == nil { showCancelledAction(notice) }
            await scanDevicesLocked(background: true)
            return .cancelled
        } catch {
            finishOperation()
            transitions.dropPin(device.devicePath)
            alert = deviceErrorAlert(error, on: device, action: action)
            // 推出失败时分区可能已卸载，按真实状态回读后再恢复文件监听。
            await scanDevicesLocked(background: true)
            if action == .mount { scanQueue.requestAutoMount() }
            return .failed
        }
    }

    func deviceExecutionChanged(
        _ action: DeviceAction, on device: NTFSDevice, remaining: ArraySlice<NTFSDevice> = [],
        batch: BatchNotice? = nil
    ) -> @MainActor (Bool) -> Void {
        let progress = executionProgress(action, on: device, remaining: remaining)
        // 只有服务完成授权、首次开始修复才固定只读；等待或取消密码不改变偏好。
        var didStart = false
        return { [weak self] executing in
            if executing, !didStart, let self {
                didStart = true
                // 首次真正执行才上屏，卷间刷新和再次授权不收起。其他进度显示仍逐卷更新。
                if let batch, !self.islandBatches.contains(where: { $0.id == batch.id }) {
                    self.islandBatches.append(batch)
                }
                if action == .repair { self.keepReadOnly(device) }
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
        // Eject is unprivileged. All other native actions must finish or fail here,
        // before any password prompt, legacy probe, sudo or destructive operation.
        if settings.authorizationMode == .system, action != .eject {
            let request = try service.systemRequest(for: action, device: device)
            try await mountAuthorization.perform(request, keep: settings.keepAuthorization) {
                service.executionChanged(true)
            }
            let success = try await service.confirmSystemResult(request.operation, device: device)
            if action == .mount {
                AutoMount.clearManualReadOnly(device, settings: &settings)
                persist()
            } else if action == .restore {
                keepReadOnly(device)
            }
            return success
        }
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
        if let id = original.mediaID, id != live.mediaID { return nil }
        if let uuid = original.volumeUuid, !uuid.isEmpty, uuid != live.volumeUuid { return nil }
        if let uuid = original.partitionUuid, !uuid.isEmpty, uuid != live.partitionUuid { return nil }
        if let identity = original.formatIdentity, identity != live.formatIdentity { return nil }
        if !original.hasStableFormatIdentity, original.volumeName != live.volumeName { return nil }
        return live
    }

    /// 等待扫描或其他任务期间可能已拔盘、换盘，或已经达到目标状态。
    private func readyDevice(_ original: NTFSDevice, for action: DeviceAction, owner: UUID?) -> NTFSDevice? {
        // 首次预留之后，每一项都要重新检查。批量中途回读失败时不能沿用旧快照。
        guard quitPhase == .idle, !Task.isCancelled, !scanQueue.lastReadFailed,
              !conflicts(action, on: original, except: owner),
              let live = currentDevice(matching: original) else { return nil }
        switch action {
        case .mount where live.isReadWrite, .restore where !live.isReadWrite, .unmount where live.needsMount:
            return nil
        case .mount, .restore, .unmount, .eject:
            return live
        case .repair, .rename, .format:
            guard !live.needsMount, live.isReadOnly == original.isReadOnly,
                  live.volumeName == original.volumeName, action != .format || live.canFormat else { return nil }
            return live
        }
    }

    func deviceErrorAlert(_ error: Error, on device: NTFSDevice, action: DeviceAction = .mount) -> AppAlert {
        var alert = AppAlert(title: L10n.t("messages.\(action.rawValue)Error"),
                             message: L10n.t("errors.checkDisk"), kind: .error,
                             volume: device.noticeName(in: devices))
        switch error {
        case AppError.mountTimeout:
            alert.title = L10n.t("messages.mountTimeout.title")
            alert.message = error.localizedDescription
            alert.symbol = "clock.badge.exclamationmark"
            alert.hints = [.closeApps, .permissions, .windows]
        case AppError.timeout:
            alert.message = L10n.t("messages.operationTimeout")
            alert.symbol = "clock.badge.exclamationmark"
        case AppError.coded(let code):
            alert.applyDeviceCode(code)
        case AppError.failed(let detail):
            alert.applyCommandFailure(detail)
        case AppError.missingTool:
            alert.message = L10n.t("errors.tool")
        case AppError.unmountNotPermitted:
            alert.applyAccessDenied()
        case AppError.uncleanVolume:
            alert.applyUnsafeVolume()
        case let app as AppError:
            alert.message = app.localizedDescription
        default:
            alert.applyCommandFailure(error.localizedDescription)
        }
        return alert
    }
}

private extension AppAlert {
    mutating func applyAccessDenied() {
        message = L10n.t("errors.denied")
        symbol = "lock.shield"
        hints = [.closeApps, .permissions]
    }

    mutating func applyUnsafeVolume() {
        message = L10n.t("errors.unsafeVolume")
        symbol = "externaldrive.badge.exclamationmark"
        hints = [.windows]
    }

    // 只用原始输出判断原因，不把 stderr、路径或内部码插入译文。
    mutating func applyCommandFailure(_ detail: String) {
        if NTFSMountIssue.isUnclean(detail) {
            applyUnsafeVolume()
            return
        }
        switch VolumeUnmount.classify(detail) {
        case .notPermitted: applyAccessDenied()
        case .busy:
            message = L10n.t("errors.busy")
            hints = [.closeApps]
        case .alreadyUnmounted, .other: break
        }
    }

    mutating func applyDeviceCode(_ code: String) {
        let parts = code.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard let stage = parts.first else { return }
        let key: String
        switch stage {
        case "REPAIR_INVALID_PATH": key = "messages.repairDeviceUnavailable"
        case "RENAME_INVALID_PATH": key = "messages.renameDeviceUnavailable"
        case "FORMAT_INVALID_PATH": key = "messages.formatDeviceUnavailable"
        case "RENAME_INVALID_NAME": key = "messages.renameInvalidName"
        case "RENAME_TOOL_MISSING": key = "messages.renameToolMissing"
        case "FORMAT_NOT_ALLOWED": key = "messages.formatNotAllowed"
        case "FORMAT_TOOL_MISSING": key = "messages.formatToolMissing"
        case "REPAIR_UNMOUNT_FAILED": key = "messages.repairUnmountFailed"
        case "REPAIR_FILESYSTEM_FAILED": key = "messages.repairFilesystemFailed"
        case "REPAIR_REMOUNT_FAILED": key = "messages.repairRemountFailed"
        case "RENAME_UNMOUNT_FAILED": key = "messages.renameUnmountFailed"
        case "RENAME_LABEL_FAILED": key = "errors.labelWrite"
        case "RENAME_REMOUNT_FAILED": key = "messages.renameRemountFailed"
        case "FORMAT_ERASE_FAILED": key = "messages.formatEraseFailed"
        case "FORMAT_UNMOUNT_FAILED": key = "messages.formatUnmountFailed"
        case "FORMAT_MKNTFS_FAILED": key = "messages.formatMkntfsFailed"
        case "FORMAT_REMOUNT_FAILED": key = "messages.formatRemountFailed"
        default: return
        }
        // 保留已经完成的步骤，尤其不能让用户误以为需要再次抹盘。
        if stage.hasSuffix("_REMOUNT_FAILED") { title = L10n.t("messages.mountError") }
        if parts.count == 2 { applyCommandFailure(String(parts[1])) }
        message = L10n.t(key, ["error": message])
    }
}
