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
    fileprivate var rescanRequested = false
    /// 合并插盘事件时，不能被当前扫描的 applyAutoMount: false 吃掉。
    fileprivate var rescanWantsAutoMount = false

    // 扫描会逐盘异步读取。期间收到的断开事件优先于这一轮的旧结果，不影响后续同号盘。
    private var removals: [UUID: Set<String>] = [:]

    func noteDisappearance(_ bsdName: String) {
        for id in removals.keys { removals[id]?.insert(bsdName) }
    }

    func read(
        _ known: [NTFSDevice], using scan: ([NTFSDevice]) async -> [NTFSDevice] = DeviceScanner.scan
    ) async -> [NTFSDevice] {
        let id = UUID()
        removals[id] = []
        let scanned = await scan(known)
        guard let gone = removals.removeValue(forKey: id), !gone.isEmpty else { return scanned }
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

    func refreshDevices(applyAutoMount: Bool = true, background: Bool = true) async {
        guard DeviceScanCommit.decide(quitPhase).allowsScan else { return }
        if isScanningDevices {
            scanQueue.rescanRequested = true
            if applyAutoMount { scanQueue.rescanWantsAutoMount = true }
            return
        }
        await scanDevicesLocked(background: background)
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

    // 普通扫描可能读到旧分区或刚写完、尚未挂载的新分区。只有该盘自己的
    // 格式化回读可以重新发布它，其他磁盘仍照常更新。
    func mergedDeviceScan(_ scanned: [NTFSDevice], readingBackFormat parent: String? = nil) -> [NTFSDevice] {
        let merged = transitions.merge(scanned, held: devices)
        guard case .format = bottomProgress.publishedKind else { return merged }
        return merged.filter { $0.parentDisk == parent || !bottomProgress.isFormatting(parentDisk: $0.parentDisk) }
    }

    private func scanDevicesLocked(background: Bool) async {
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
            let scanned = await scanQueue.read(transitions.knownDevices + devices)
            if Task.isCancelled {
                scanQueue.rescanRequested = true
                return
            }
            guard DeviceScanCommit.decide(quitPhase) != .drop else { return }
            publishScannedDevices(mergedDeviceScan(scanned))
            autoMount.prune(devices: devices)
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
        } while scanQueue.rescanRequested && DeviceScanCommit.decide(quitPhase) == .publish
    }

    /// 挂载表偶发滞后，短重试直到状态与操作预期一致，再交给常规刷新。
    func refreshDevicesAfterAction(
        _ action: DeviceAction,
        device: NTFSDevice,
        applyAutoMount shouldAutoMount: Bool,
        scan: ([NTFSDevice]) async -> [NTFSDevice] = DeviceScanner.scan,
        onReadback: () -> Void
    ) async {
        // 合并期间 DiskMonitor 触发的刷新，避免旧结果盖住乐观态。最多等现有扫描约 2 秒。
        var waited = 0
        while isScanningDevices, waited < 40 {
            scanQueue.rescanRequested = true
            try? await Task.sleep(nanoseconds: 50_000_000)
            waited += 1
        }
        beginDeviceScan(background: true)
        for attempt in 0..<10 {
            let scanned = await scanQueue.read(transitions.knownDevices + devices, using: scan)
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

        let pendingRescan = scanQueue.rescanRequested
        scanQueue.rescanRequested = false
        endDeviceScan()
        // 即使回读重试用尽或正在退出，也要在补扫和自动挂载前结束本次操作。
        onReadback()
        switch DeviceScanCommit.decide(quitPhase) {
        case .drop:
            return
        case .publishWithoutSideEffects:
            scanQueue.rescanRequested = true
            return
        case .publish:
            break
        }

        // 释放扫描锁后再补扫，避免嵌套挂载死锁或漏掉同盘后到的分区。
        if pendingRescan {
            await refreshDevices(applyAutoMount: shouldAutoMount)
        } else if shouldAutoMount {
            await applyAutoMount(explicit: false)
        }
    }
}
