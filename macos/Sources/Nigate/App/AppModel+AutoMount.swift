import Foundation

/// 每个 AppModel 独立记录自动挂载尝试，嵌套扫描只能排队，不能重复挂载。
@MainActor
final class AutoMountSession {
    fileprivate var attempted = Set<String>()
    fileprivate var cooldown: [String: Date] = [:]
    fileprivate var inProgress = Set<String>()
    fileprivate var running = false
    fileprivate var queued = false
    fileprivate var queuedExplicit = false

    func prune(devices: [NTFSDevice]) {
        attempted = AutoMount.pruningStale(attempted, devices: devices)
    }

    func deferMounting(_ device: NTFSDevice) {
        let until = Date().addingTimeInterval(90)
        cooldown[device.identity] = until
        cooldown[device.disk] = until
    }
}

extension AppModel {
    func applyAutoMount(explicit: Bool) async {
        guard quitPhase == .idle else { return }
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
                if isDeviceBusy(device) || transitions.isPinned(device.devicePath) { return false }
                if !explicitPass && keysFor(device).contains(where: {
                    autoMount.attempted.contains($0) || autoMount.inProgress.contains($0)
                }) {
                    return false
                }
                return true
            }
            for index in pending.indices {
                var device = pending[index]
                if let live = devices.first(where: { $0.devicePath == device.devicePath || $0.disk == device.disk }) {
                    device = live
                }
                // 等待前一卷期间，当前卷可能已开始修复或被固定只读，不能再按旧队列转读写。
                guard !isDeviceBusy(device), !transitions.isPinned(device.devicePath),
                      !AutoMount.isManuallyReadOnly(device, settings: settings) else { continue }
                let keys = keysFor(device)
                autoMount.attempted.formUnion(keys)
                // 队列等待期间已变成读写，不能再卸再挂。
                if device.isReadWrite { continue }
                autoMount.inProgress.formUnion(keys)
                defer { autoMount.inProgress.subtract(keys) }
                guard quitPhase == .idle else { return }
                await run(.mount, device, remaining: pending[(index + 1)...])
            }
        } while AutoMount.shouldContinue(queued: autoMount.queued) && quitPhase == .idle
    }
}
