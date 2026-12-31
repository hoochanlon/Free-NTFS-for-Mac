import Foundation

struct AppToast: Equatable {
    let text: String
    var isError = false
}

enum ToastDedup {
    /// 非设备提示仍按文案去重。
    static let window: TimeInterval = 15

    static func shouldPresent(_ message: String, recent: [String: Date], now: Date) -> Bool {
        guard let seen = recent[message] else { return true }
        return now.timeIntervalSince(seen) >= window
    }
}

/// 时间窗从上一次放行开始算；被拦截的重复事件不续期。
struct DeviceNoticeWindow {
    private(set) var deadlines: [DeviceNotice.Key: ContinuousClock.Instant] = [:]

    private var batchOwners: [DeviceNotice.Key: UUID] = [:]

    mutating func admit(_ key: DeviceNotice.Key, at now: ContinuousClock.Instant = .now, batchID: UUID? = nil) -> Bool {
        deadlines = deadlines.filter { $0.value > now }
        batchOwners = batchOwners.filter { deadlines[$0.key] != nil }
        // 同一自动挂载批次经过弹窗暂停或其他磁盘后，继续原进度而不续期。
        if deadlines[key] != nil { return batchID != nil && batchOwners[key] == batchID }
        deadlines[key] = now + .seconds(15)
        batchOwners[key] = batchID
        return true
    }
}

extension AppModel {
    func publishDeviceResult(_ result: DeviceNotice.Result) {
        let showInTray = if case .disconnected = result.key.phase { true } else { false }
        guard showInTray || settings.dynamicIslandHints, deviceNoticeWindow.admit(result.key) else { return }
        if showInTray { enqueueTrayDisconnect(result) }
        if settings.dynamicIslandHints { deviceResults.send(result) }
    }

    // 高优先级提示显示期间不覆盖为活动状态。
    var activityLines: [(text: String, kind: DiskActivityKind)] {
        guard let text = fleetActivity.text, statusText == text else { return [] }
        let mixed = fleetActivity.mixedLines
        return mixed.isEmpty ? [(text, fleetActivity.kind)] : mixed
    }

    // 使用随包驱动时不依赖用户安装的 Homebrew ntfs-3g；依赖页仍如实显示探测结果。
    var missingMountDependencies: Bool {
        if settings.authorizationMode == .system {
            return dependencies.isProbed && (!dependencies.macosVersion || !dependencies.macfuse)
        }
        return dependencies.missingCore
    }

    func updateStatus() {
        if !dependencies.isProbed {
            statusText = L10n.t("status.checking")
            return
        }
        if missingMountDependencies {
            statusText = L10n.t("status.missingDeps")
            return
        }
        switch deviceListAppearance {
        case .formatting:
            statusText = L10n.t("status.formatting")
        case .scanning:
            statusText = L10n.t("status.scanningDevices")
        case .empty:
            statusText = L10n.t("status.waitingDevices")
        case .cards:
            statusText = fleetActivity.text ?? DeviceFleetStatus.text(devices: devices)
        }
    }

    /// 只在开始执行时决定灵动岛是否展示。批量操作由整批接管，不能为每一卷
    /// 占用单卷的时间窗，也不能在整批被过滤时退回到逐卷提示。
    private func islandTarget(_ action: DeviceAction, on device: NTFSDevice) -> BottomProgressSession.IslandTarget {
        if islandBatches.contains(where: {
            $0.notice.action == action && $0.notice.identities.contains(device.identity)
        }) { return .hidden }
        let key = DeviceNotice.Key(action: action, identities: [device.identity], phase: .progress)
        guard !settings.dynamicIslandHints || deviceNoticeWindow.admit(key) else { return .hidden }
        return .visible(identity: device.identity, name: device.noticeName(in: devices))
    }

    func beginProgress(_ operation: BottomProgressSession.Operation, for targets: [NTFSDevice]) {
        let changed = bottomProgress.begin(operation, devices: targets) { id in
            guard let device = targets.first(where: { $0.devicePath == id }) else { return .hidden }
            return self.islandTarget(operation.action, on: device)
        }
        if changed { publishBottomProgress() }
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
        // 授权暂停后仍是同一次执行。可见和隐藏都要记住，刷新不能重新计时。
        var decision: BottomProgressSession.IslandTarget?
        return { [weak self] executing in
            guard let self else { return }
            if executing {
                let targets = [device] + remaining
                var changed = false
                for operation in operations {
                    let began = self.bottomProgress.begin(operation, devices: targets, owner: owner) { id in
                        // 未执行的卷仍参加状态栏汇总，不提前消耗其时间窗。
                        guard id == device.devicePath else { return .hidden }
                        if let decision { return decision }
                        let target = self.islandTarget(action, on: device)
                        decision = target
                        return target
                    }
                    if began { changed = true }
                }
                if changed { self.publishBottomProgress() }
            } else if self.bottomProgress.finish(owner: owner) {
                self.publishBottomProgress()
            }
        }
    }

    func publishBottomProgress() {
        let previousAppearance = deviceListAppearance
        progressHint = bottomProgress.text(devices: devices, pendingEjections: Set(pendingEjections.keys)) { key, params in
            L10n.t(key, params)
        }
        if deviceListAppearance != previousAppearance { updateStatus() }
        updateOperationRing()
    }
}
