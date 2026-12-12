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
    var mixedActivityLines: [(text: String, kind: DiskActivityKind)] {
        guard statusText == fleetActivity.text else { return [] }
        return fleetActivity.mixedLines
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

    func publishBottomProgress() {
        progressHint = bottomProgress.text(devices: devices) { key, params in
            L10n.t(key, params)
        }
    }
}
