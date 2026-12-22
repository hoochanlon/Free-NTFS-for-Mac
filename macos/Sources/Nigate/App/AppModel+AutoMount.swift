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

    func prune(devices: [NTFSDevice]) {
        attempted = AutoMount.pruningStale(attempted, devices: devices)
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
            for index in pending.indices {
                guard canAutoMountNow else { return }
                // 复核排队前的身份和当前挂载状态。不能把旧任务转给复用盘号的新卷，
                // 也不能把刚被用户卸载或预留给批量操作的卷自动挂回来。
                guard let device = currentDevice(matching: pending[index]),
                      !conflicts(.mount, on: device), !transitions.isPinned(device.devicePath),
                      !AutoMount.isManuallyReadOnly(device, settings: settings),
                      !device.needsMount || AutoMount.isNameCollisionLeftover(device, among: devices) else { continue }
                let keys = keysFor(device)
                autoMount.attempted.formUnion(keys)
                // 队列等待期间已变成读写，不能再卸再挂。
                if device.isReadWrite { continue }
                autoMount.inProgress.formUnion(keys)
                defer { autoMount.inProgress.subtract(keys) }
                await runAutomaticMount(device, remaining: pending[(index + 1)...])
            }
        } while AutoMount.shouldContinue(queued: autoMount.queued) && quitPhase == .idle
    }
}
