import Foundation

/// 每个 AppModel 独立记录自动挂载尝试，嵌套扫描只能排队，不能重复挂载。
@MainActor
final class AutoMountSession {
    fileprivate var attempted = Set<String>()
    fileprivate var cooldown: [String: Date] = [:]
    fileprivate var inProgress = Set<String>()
    fileprivate var running = false
    fileprivate var queued = false
    var deferredForDialog = false
    fileprivate var queuedExplicit = false

    // 错误弹窗会中断本轮调度。只保留提示的统计，恢复时仍由新扫描决定能挂哪些卷。
    fileprivate var pausedBatches: [String: AutomaticMountBatch] = [:]

    func prune(devices: [NTFSDevice]) {
        attempted = AutoMount.pruningStale(attempted, devices: devices)
        // 临时冷却不能跟随卷 UUID 或复用的盘号跨连接生效。手动只读偏好单独保存在 settings。
        let live = Set(devices.flatMap { [$0.identity, $0.disk] })
        let now = Date()
        cooldown = cooldown.filter { live.contains($0.key) && $0.value > now }
        pausedBatches = pausedBatches.filter { parent, _ in devices.contains { $0.parentDisk == parent } }
    }

    // 手动操作优先。卸载、推出失败或取消授权都不能被排队中的自动挂载立即反转。
    func recordManualAction(_ action: DeviceAction, on device: NTFSDevice, devices: [NTFSDevice]) {
        switch action {
        case .eject:
            for volume in devices where volume.parentDisk == device.parentDisk {
                attempted.formUnion(AutoMount.recordKeys(volume))
            }
        case .mount, .unmount:
            attempted.formUnion(AutoMount.recordKeys(device))
        default:
            break
        }
    }

    func deferMounting(_ device: NTFSDevice) {
        let until = Date().addingTimeInterval(90)
        cooldown[device.identity] = until
        cooldown[device.disk] = until
    }
}

/// 仅合并同盘的灵动岛提示，不预留整盘，也不改变挂载顺序。
private struct AutomaticMountBatch {
    let batch: AppModel.BatchNotice
    var outcomes: [String: AppModel.DeviceActionOutcome] = [:]
    var remaining: Set<String> { batch.notice.identities.subtracting(outcomes.keys) }

    init(_ targets: [NTFSDevice]) {
        let notice = DeviceNotice(batch: .mount, title: L10n.t("devices.mountAll"), targets: targets)
        batch = AppModel.BatchNotice(id: UUID(), notice: notice)
    }
}

extension AppModel {
    // 关闭确认框的同一轮事件里可能马上启动手动操作。等预留完成，再决定能否自动挂载。
    func resumeAutoMountAfterDialog() {
        guard autoMount.deferredForDialog else { return }
        autoMount.deferredForDialog = false
        Task { await resumeDeviceRefresh(applyAutoMount: true) }
    }

    private var canAutoMountNow: Bool {
        guard quitPhase == .idle, !Task.isCancelled, !scanQueue.lastReadFailed else { return false }
        guard !scanQueue.occupied, deviceReservations.isEmpty else {
            scanQueue.requestAutoMount()
            return false
        }
        guard !hasPresentedDialog else {
            autoMount.deferredForDialog = true
            return false
        }
        return true
    }

    func applyAutoMount(explicit: Bool) async {
        // 临时配置不读取日常的手动只读记录，不能据此自动把真盘转为读写。
        guard !NigateProfile.current.isFresh, canAutoMountNow else { return }
        // 外层正在串行挂 [A,B] 时，A 成功后的刷新不能再次执行 B。
        switch AutoMount.admit(running: autoMount.running) {
        case .queue:
            autoMount.queued = true
            if explicit { autoMount.queuedExplicit = true }
            return
        case .enter:
            break
        }
        autoMount.running = true
        defer { autoMount.running = false }

        var passExplicit = explicit
        repeat {
            autoMount.queued = false
            let explicitPass = passExplicit || autoMount.queuedExplicit
            autoMount.queuedExplicit = false
            passExplicit = false

            let targets = AutoMount.targets(
                devices: devices,
                settings: settings,
                attempted: autoMount.attempted,
                cooldown: autoMount.cooldown,
                inProgress: autoMount.inProgress,
                explicit: explicitPass
            )
            let known = devices
            let keysFor: (NTFSDevice) -> Set<String> = { device in
                Set(
                    known
                        .filter { $0.sameMount(as: device) }
                        .flatMap(AutoMount.recordKeys)
                        + AutoMount.recordKeys(device)
                )
            }
            let pending = targets.filter { device in
                if conflicts(.mount, on: device) || transitions.isPinned(device.devicePath) { return false }
                if !explicitPass && keysFor(device).contains(where: {
                    autoMount.attempted.contains($0) || autoMount.inProgress.contains($0)
                }) {
                    return false
                }
                return true
            }
            let completed = await runAutomaticMounts(pending) { original, remaining, batch in
                // 复核排队前的身份和当前挂载状态。不能把旧任务转给复用盘号的新卷，
                // 也不能把刚被用户卸载或预留给批量操作的卷自动挂回来。
                guard let device = currentDevice(matching: original),
                      !conflicts(.mount, on: device), !transitions.isPinned(device.devicePath),
                      !AutoMount.isManuallyReadOnly(device, settings: settings),
                      !device.needsMount || AutoMount.isNameCollisionLeftover(device, among: devices) else { return .skipped }
                let keys = keysFor(device)
                autoMount.attempted.formUnion(keys)
                // 队列等待期间已变成读写，不能再卸再挂。
                if device.isReadWrite { return .skipped }
                autoMount.inProgress.formUnion(keys)
                defer { autoMount.inProgress.subtract(keys) }
                return await runAutomaticMount(device, remaining: remaining, batch: batch)
            }
            if !completed { return }
        } while AutoMount.shouldContinue(queued: autoMount.queued) && quitPhase == .idle
    }

    // 返回 false 表示当前调度需要让位，不能立即进入下一轮自动挂载。
    func runAutomaticMounts(
        _ pending: [NTFSDevice],
        mount: @MainActor (NTFSDevice, ArraySlice<NTFSDevice>, BatchNotice?) async -> DeviceActionOutcome
    ) async -> Bool {
        let groups = Dictionary(grouping: pending, by: \.parentDisk)
        var batches = autoMount.pausedBatches
        autoMount.pausedBatches.removeAll()
        // 用户处理弹窗期间可能手动操作或换盘。只有剩余目标完全相同才能接续旧提示。
        for (disk, paused) in batches where paused.remaining != Set(groups[disk, default: []].map(\.identity)) {
            finishAutomaticBatch(paused)
            batches.removeValue(forKey: disk)
        }
        for (disk, targets) in groups where targets.count > 1 && batches[disk] == nil {
            batches[disk] = AutomaticMountBatch(targets)
        }

        for index in pending.indices {
            guard canAutoMountNow else {
                for (disk, paused) in batches where !paused.outcomes.isEmpty {
                    if autoMount.deferredForDialog {
                        islandBatches.removeAll { $0.id == paused.batch.id }
                        autoMount.pausedBatches[disk] = paused
                    } else {
                        finishAutomaticBatch(paused)
                    }
                }
                return false
            }
            let target = pending[index]
            let disk = target.parentDisk
            let remaining = pending[(index + 1)...]
            let outcome = await mount(target, remaining, batches[disk]?.batch)
            guard var group = batches[disk] else { continue }
            group.outcomes[target.identity] = outcome
            if group.remaining.isEmpty {
                finishAutomaticBatch(group)
                batches.removeValue(forKey: disk)
            } else {
                // 交错排列时不能用上一块盘的批量进度遮住下一块盘。
                if remaining.first?.parentDisk != disk {
                    islandBatches.removeAll { $0.id == group.batch.id }
                }
                batches[disk] = group
            }
        }
        return true
    }

    private func finishAutomaticBatch(_ group: AutomaticMountBatch) {
        defer { islandBatches.removeAll { $0.id == group.batch.id } }
        let outcomes = group.outcomes.values
        guard outcomes.contains(where: { $0 != .skipped }) else { return }
        publishBatchResult(group.batch.notice,
                           succeeded: outcomes.count { $0 == .succeeded },
                           cancelled: outcomes.count { $0 == .cancelled },
                           skipped: outcomes.count { $0 == .skipped } + group.remaining.count)
    }
}
