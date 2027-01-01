import Foundation

/// 确认退出时仍发布设备卡片，但不触发挂载等副作用。
enum DeviceScanCommit: Equatable {
    case publish
    case publishWithoutSideEffects
    case drop

    static func decide(_ phase: AppQuitPhase) -> DeviceScanCommit {
        switch phase {
        case .idle: return .publish
        case .confirming: return .publishWithoutSideEffects
        case .exiting: return .drop
        }
    }

    var allowsScan: Bool { self != .drop }
}

enum DeviceListAppearance: Equatable {
    case cards
    case formatting
    case scanning
    case empty

    static func decide(
        deviceCount: Int,
        isScanning: Bool,
        didFinish: Bool,
        rescanPending: Bool,
        quitPhase: AppQuitPhase,
        progress: BottomProgress.Kind? = nil
    ) -> DeviceListAppearance {
        if deviceCount > 0 { return .cards }
        // 重建分区时，旧卷消失和后台扫描都不代表格式化已结束。
        if case .format = progress { return .formatting }
        if isScanning || !didFinish || rescanPending { return .scanning }
        if quitPhase == .confirming { return .scanning }
        return .empty
    }
}

@MainActor
final class DeviceScanQueue {
    // 监控回调和操作回读属于后台刷新，首扫后不要用扫描页覆盖稳定的空状态。
    var keepsEmptyState = false
    fileprivate var startupRecheckPending = false
    fileprivate var rescanRequested = false
    /// 合并插盘事件时，不能被当前扫描的 applyAutoMount: false 吃掉。
    fileprivate var rescanWantsAutoMount = false

    // 全盘扫描会打开分区、查询挂载点。扫描、命令及其回读串行；自动挂载在释放后再调度。
    private(set) var occupied = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    fileprivate var hasWaitingAction: Bool { !waiters.isEmpty }

    func requestAutoMount() { rescanWantsAutoMount = true }

    func withAccess(_ work: @MainActor () async -> Void) async {
        if occupied {
            await withCheckedContinuation { waiters.append($0) }
        } else {
            occupied = true
        }
        defer {
            if waiters.isEmpty { occupied = false }
            else { waiters.removeFirst().resume() }
        }
        await work()
    }

    // 扫描会逐盘异步读取。期间收到的断开事件优先于这一轮的旧结果，不影响后续同号盘。
    private var removals: [UUID: Set<String>] = [:]
    fileprivate(set) var lastReadFailed = false
    fileprivate var failedProbe: DeviceScanner.Probe?
    var scanner: @MainActor ([NTFSDevice]) async throws -> [NTFSDevice]? = DeviceScanner.scan

    func noteDisappearance(_ bsdName: String) {
        for id in removals.keys { removals[id]?.insert(bsdName) }
    }

    func read(
        _ known: [NTFSDevice], using scan: (@MainActor ([NTFSDevice]) async -> [NTFSDevice]?)? = nil
    ) async -> [NTFSDevice]? {
        let id = UUID()
        removals[id] = []
        let result: [NTFSDevice]?
        do {
            result = try await (scan ?? scanner)(known)
            failedProbe = nil
        } catch {
            result = nil
            failedProbe = error as? DeviceScanner.Probe
        }
        let gone = removals.removeValue(forKey: id) ?? []
        lastReadFailed = result == nil || Task.isCancelled
        guard let scanned = result, !Task.isCancelled else { return nil }
        return scanned.filter { !gone.contains($0.disk) && !gone.contains($0.parentDisk) }
    }
}

extension AppModel {
    var deviceListAppearance: DeviceListAppearance {
        let background = scanQueue.keepsEmptyState && didFinishDeviceScan && quitPhase == .idle
        return .decide(
            deviceCount: devices.count,
            isScanning: isScanningDevices && !background,
            didFinish: didFinishDeviceScan,
            rescanPending: scanQueue.rescanRequested && !background,
            quitPhase: quitPhase,
            progress: bottomProgress.publishedKind
        )
    }

    var shouldResumeScanAfterQuitCancellation: Bool {
        scanQueue.rescanRequested || !didFinishDeviceScan || devices.isEmpty
    }

    func mountedWholeDisks() -> [String] {
        Array(Set(devices.filter { $0.isMounted && !$0.isUnmounted }.map(\.parentDisk))).sorted()
    }

    func refreshDevicesAtStartup(checkDependencies: @MainActor () async -> Void) async {
        // 依赖探测结束后本来就要复查，首轮及其间的磁盘通知不单独报告失败。
        scanQueue.startupRecheckPending = true
        async let firstScan: Void = refreshDevices(applyAutoMount: false)
        await checkDependencies()
        await firstScan
        scanQueue.startupRecheckPending = false
        await refreshDevices()
    }

    func refreshDevices(applyAutoMount: Bool = true, background: Bool = true) async {
        guard DeviceScanCommit.decide(quitPhase).allowsScan else { return }
        if isScanningDevices || scanQueue.occupied || !deviceReservations.isEmpty {
            scanQueue.rescanRequested = true
            if applyAutoMount { scanQueue.rescanWantsAutoMount = true }
            return
        }
        await scanQueue.withAccess {
            await self.scanDevicesLocked(background: background)
        }
        await resumeDeviceRefresh(applyAutoMount: applyAutoMount)
    }

    /// 扫描与命令都可能收到合并请求。若已有下一项接手，交给最后释放的任务处理。
    func resumeDeviceRefresh(applyAutoMount: Bool) async {
        if scanQueue.occupied || !deviceReservations.isEmpty {
            if applyAutoMount { scanQueue.rescanWantsAutoMount = true }
            return
        }
        switch DeviceScanCommit.decide(quitPhase) {
        case .drop:
            return
        case .publishWithoutSideEffects:
            // 自动挂载会弹密码，等用户取消退出再做。
            scanQueue.rescanRequested = true
            if applyAutoMount { scanQueue.rescanWantsAutoMount = true }
            return
        case .publish:
            break
        }
        if scanQueue.rescanRequested, !Task.isCancelled {
            await refreshDevices(applyAutoMount: applyAutoMount)
            return
        }
        // 自动挂载可能再次触发扫描，必须在扫描锁外执行。
        let wantsAuto = AutoMount.shouldApply(
            scanRequestedAuto: applyAutoMount,
            coalescedAuto: scanQueue.rescanWantsAutoMount
        )
        scanQueue.rescanWantsAutoMount = false
        if wantsAuto {
            await self.applyAutoMount(explicit: false)
        }
    }

    // 快速拔插可能没有空扫描或断开回调，甚至盘号和卷 UUID 都没变。
    // 必须在合并卡片前处理，否则上一轮的读写状态会遮住刚插入的只读卷。
    private func clearReplacedConnections(in scanned: [NTFSDevice]) {
        let previous = transitions.knownDevices + devices
        let replaced = Set(previous.compactMap { old -> String? in
            guard let oldID = old.mediaID,
                  let current = scanned.first(where: { $0.parentDisk == old.parentDisk })
                    ?? scanned.first(where: { $0.sameMount(as: old) }),
                  let newID = current.mediaID, newID != oldID else { return nil }
            return old.parentDisk
        })
        guard !replaced.isEmpty else { return }
        for parent in replaced { transitions.forgetDisk(parent) }
        autoMount.prune(devices: devices.filter { !replaced.contains($0.parentDisk) })
    }

    // 普通扫描可能读到旧分区或刚写完、尚未挂载的新分区。只有该盘自己的
    // 格式化回读可以重新发布它，其他磁盘仍照常更新。
    func mergedDeviceScan(_ scanned: [NTFSDevice], readingBackFormat parent: String? = nil) -> [NTFSDevice] {
        clearReplacedConnections(in: scanned)
        let merged = transitions.merge(scanned, held: devices)
        guard case .format = bottomProgress.publishedKind else { return merged }
        return merged.filter { $0.parentDisk == parent || !bottomProgress.isFormatting(parentDisk: $0.parentDisk) }
    }

    func scanDevicesLocked(background: Bool) async {
        beginDeviceScan(background: background)
        var published = false
        updateStatus()
        TrayController.shared.reload()
        defer {
            endDeviceScan(published: published)
            updateStatus()
            TrayController.shared.reload()
        }
        repeat {
            if DeviceScanCommit.decide(quitPhase) == .drop { return }
            scanQueue.rescanRequested = false
            // 复查请求可能在本轮读取期间被合并，按本轮开始时的状态判断。
            let awaitingRecheck = background && scanQueue.startupRecheckPending
            guard let scanned = await scanQueue.read(transitions.knownDevices + devices) else {
                guard !Task.isCancelled, quitPhase == .idle, !awaitingRecheck else { return }
                // 留住可信快照；同一批合并扫描中已经发布过空列表也算成功。
                if !background || (!didFinishDeviceScan && !published) {
                    let command = scanQueue.failedProbe?.rawValue ?? "mount / diskutil list"
                    showToast(L10n.t("messages.refreshFailed", ["error": command]), isError: true)
                }
                published = true
                return
            }
            guard DeviceScanCommit.decide(quitPhase) != .drop else { return }
            publishScannedDevices(mergedDeviceScan(scanned))
            published = true
            updateStatus()
            publishDiskActivity()
            TrayController.shared.reload()
            publishBottomProgress()
            if DeviceScanCommit.decide(quitPhase) == .publish {
                sleepGuard.setMode(settings.sleepMode, disks: mountedWholeDisks())
            } else {
                scanQueue.rescanRequested = true
            }
        } while scanQueue.rescanRequested && !scanQueue.hasWaitingAction && DeviceScanCommit.decide(quitPhase) == .publish
    }

    /// 挂载表偶发滞后，短重试直到状态与操作预期一致，再交给常规刷新。
    func refreshDevicesAfterAction(
        _ action: DeviceAction,
        device: NTFSDevice,
        scan: (@MainActor ([NTFSDevice]) async -> [NTFSDevice]?)? = nil,
        onReadback: () -> Void
    ) async {
        // 调用方持有扫描队列，命令期间的通知由本次回读覆盖，回读期间的新通知仍需补扫。
        scanQueue.rescanRequested = false
        beginDeviceScan(background: true)
        for attempt in 0..<10 {
            guard let scanned = await scanQueue.read(transitions.knownDevices + devices, using: scan) else {
                // 本次回读不可用，释放操作后只补扫一次，避免十轮连续超时。
                scanQueue.rescanRequested = true
                break
            }
            if DeviceScanCommit.decide(quitPhase) == .drop { break }
            // 必须对照真实扫描结果，而不是已经钉住的卡片。
            if transitions.matches(scanned, after: action, device: device) || attempt == 9 {
                let merged = mergedDeviceScan(scanned, readingBackFormat: action == .format ? device.parentDisk : nil)
                publishScannedDevices(merged)
                updateStatus()
                publishDiskActivity()
                publishBottomProgress()
                if DeviceScanCommit.decide(quitPhase) == .publish {
                    sleepGuard.setMode(settings.sleepMode, disks: mountedWholeDisks())
                    TrayController.shared.syncAfterAction()
                } else {
                    TrayController.shared.reload()
                    scanQueue.rescanRequested = true
                }
                break
            }
            try? await Task.sleep(nanoseconds: 150_000_000)
        }

        endDeviceScan()
        // 即使回读重试用尽或正在退出，也要在补扫和自动挂载前结束本次操作。
        onReadback()
    }
}
