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
    case scanning
    case empty

    static func decide(
        deviceCount: Int,
        isScanning: Bool,
        didFinish: Bool,
        rescanPending: Bool,
        quitPhase: AppQuitPhase
    ) -> DeviceListAppearance {
        if deviceCount > 0 { return .cards }
        if isScanning || !didFinish || rescanPending { return .scanning }
        if quitPhase == .confirming { return .scanning }
        return .empty
    }
}

@MainActor
final class DeviceScanQueue {
    fileprivate var rescanRequested = false
    /// 合并插盘事件时，不能被当前扫描的 applyAutoMount: false 吃掉。
    fileprivate var rescanWantsAutoMount = false
}

extension AppModel {
    var deviceListAppearance: DeviceListAppearance {
        .decide(
            deviceCount: devices.count,
            isScanning: isScanningDevices,
            didFinish: didFinishDeviceScan,
            rescanPending: scanQueue.rescanRequested,
            quitPhase: quitPhase
        )
    }

    var shouldResumeScanAfterQuitCancellation: Bool {
        scanQueue.rescanRequested || !didFinishDeviceScan || devices.isEmpty
    }

    func mountedWholeDisks() -> [String] {
        Array(Set(devices.filter { $0.isMounted && !$0.isUnmounted }.map(\.parentDisk))).sorted()
    }

    func refreshDevices(applyAutoMount: Bool = true) async {
        guard DeviceScanCommit.decide(quitPhase).allowsScan else { return }
        if isScanningDevices {
            scanQueue.rescanRequested = true
            if applyAutoMount { scanQueue.rescanWantsAutoMount = true }
            return
        }
        await scanDevicesLocked()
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

    private func scanDevicesLocked() async {
        beginDeviceScan()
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
            let scanned = await DeviceScanner.scan(knownDevices: transitions.knownDevices + devices)
            if Task.isCancelled {
                scanQueue.rescanRequested = true
                return
            }
            guard DeviceScanCommit.decide(quitPhase) != .drop else { return }
            devices = transitions.merge(scanned, held: devices)
            rememberNTFSDevices(devices)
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
        applyAutoMount shouldAutoMount: Bool
    ) async {
        // 修复没有可对照的瞬时目标。
        if action == .repair {
            await refreshDevices(applyAutoMount: shouldAutoMount)
            return
        }

        // 合并期间 DiskMonitor 触发的刷新，避免旧结果盖住乐观态。最多等现有扫描约 2 秒。
        var waited = 0
        while isScanningDevices, waited < 40 {
            scanQueue.rescanRequested = true
            try? await Task.sleep(nanoseconds: 50_000_000)
            waited += 1
        }
        beginDeviceScan()
        for attempt in 0..<10 {
            let scanned = await DeviceScanner.scan(knownDevices: transitions.knownDevices + devices)
            if DeviceScanCommit.decide(quitPhase) == .drop { break }
            // 必须对照真实扫描结果，而不是已经钉住的卡片。
            if transitions.matches(scanned, after: action, device: device) || attempt == 9 {
                let merged = transitions.merge(scanned, held: devices)
                devices = merged
                rememberNTFSDevices(merged)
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
