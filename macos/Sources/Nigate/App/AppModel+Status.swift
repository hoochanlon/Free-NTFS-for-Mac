import Foundation

enum ToastDedup {
    /// 连续挂载同一个卷时只提示一次，不影响下一次插拔。
    static let window: TimeInterval = 15

    static func shouldPresent(_ message: String, recent: [String: Date], now: Date) -> Bool {
        guard let seen = recent[message] else { return true }
        return now.timeIntervalSince(seen) >= window
    }
}

extension AppModel {
    // 高优先级提示显示期间不覆盖为活动状态。
    var activityLines: [(text: String, kind: DiskActivityKind)] {
        guard let text = fleetActivity.text, statusText == text else { return [] }
        let mixed = fleetActivity.mixedLines
        return mixed.isEmpty ? [(text, fleetActivity.kind)] : mixed
    }

    func updateStatus() {
        if !dependencies.isProbed {
            statusText = L10n.t("status.checking")
            return
        }
        if dependencies.missingCore {
            statusText = L10n.t("status.missingDeps")
            return
        }
        switch deviceListAppearance {
        case .scanning:
            statusText = L10n.t("status.scanningDevices")
        case .empty:
            statusText = L10n.t("status.waitingDevices")
        case .cards:
            statusText = fleetActivity.text ?? DeviceFleetStatus.text(devices: devices)
        }
    }

    func beginProgress(_ operation: BottomProgressSession.Operation, for targets: [NTFSDevice]) {
        if bottomProgress.begin(operation, devices: targets) { publishBottomProgress() }
    }

    func endProgress(_ operation: BottomProgressSession.Operation, for device: NTFSDevice) {
        bottomProgress.remove(operation, id: device.devicePath)
        publishBottomProgress()
    }

    /// 队列只在某个卷实际执行时参与汇总；等待下一卷输入时不占用任何提示。
    func executionProgress(
        _ action: DeviceAction, on device: NTFSDevice, remaining: ArraySlice<NTFSDevice> = []
    ) -> @MainActor (Bool) -> Void {
        let owner = UUID()
        let operations: [BottomProgressSession.Operation]
        switch action {
        case .mount: operations = [.remount, .mount]
        case .restore: operations = [.restore]
        case .unmount: operations = [.unmount]
        case .eject: operations = [.eject]
        case .format: operations = [.format]
        case .repair: operations = [.repair]
        case .rename: return { _ in }
        }
        return { [weak self] executing in
            guard let self else { return }
            if executing {
                let targets = [device] + remaining
                var changed = false
                for operation in operations {
                    if self.bottomProgress.begin(operation, devices: targets, owner: owner) { changed = true }
                }
                if changed { self.publishBottomProgress() }
            } else if self.bottomProgress.finish(owner: owner) {
                self.publishBottomProgress()
            }
        }
    }

    func publishBottomProgress() {
        progressHint = bottomProgress.text(devices: devices) { key, params in
            L10n.t(key, params)
        }
        updateOperationRing()
    }
}
