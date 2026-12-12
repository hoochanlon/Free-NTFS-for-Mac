import Foundation

private struct CapacityProbe: Sendable {
    let devicePath: String
    let volume: String
    let previous: Capacity?
}

/// 设备列表仍由 AppModel 持有；这里只保留采样和活动过期所需的状态。
@MainActor
final class DeviceActivityMonitor {
    private weak var model: AppModel?
    private var capacityTimer: Timer?
    private var capacityRefreshInFlight = false
    private var capacityActivitySampler = CapacityActivitySampler()
    private var activityTracker = DiskActivityTracker()
    private var activityExpiryTimer: Timer?
    private lazy var volumeCopies = VolumeCopyMonitor { [weak self] in
        self?.updateActivityIndicator()
    }

    init(model: AppModel) {
        self.model = model
    }

    func start() {
        capacityTimer?.invalidate()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.volumeCopies.refresh()
                self?.refreshLiveCapacity()
            }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        capacityTimer = timer
    }

    func stop() {
        capacityTimer?.invalidate()
        capacityTimer = nil
        capacityRefreshInFlight = false
        activityExpiryTimer?.invalidate()
        activityExpiryTimer = nil
        volumeCopies.watch([])
    }

    func activity(for device: NTFSDevice) -> DiskActivityKind {
        activityTracker.kind(for: device.devicePath)
    }

    func syncMountedVolumes() {
        guard let model else { return }
        let mounted = model.devices.filter { $0.isMounted && !$0.isUnmounted }
        let mountedPaths = Set(mounted.map(\.devicePath))
        activityTracker.keepMounted(mountedPaths)
        capacityActivitySampler.keepMounted(mountedPaths)
        let paths = mounted.map(\.volume).filter { $0.hasPrefix("/") && $0 != "/" }
        volumeCopies.watch(model.quitPhase == .idle ? Set(paths) : [])
        updateActivityIndicator()
    }

    private func refreshLiveCapacity() {
        guard let model, model.quitPhase == .idle, !capacityRefreshInFlight, !model.isScanningDevices else { return }
        let probes = model.devices.compactMap { device -> CapacityProbe? in
            guard device.isMounted, !device.isUnmounted, !device.volume.isEmpty,
                  DiskSafety.deviceNodePresent(device.devicePath) else { return nil }
            return CapacityProbe(devicePath: device.devicePath, volume: device.volume, previous: device.capacity)
        }
        guard !probes.isEmpty else { return }
        capacityRefreshInFlight = true
        // FUSE 卡住时 statfs 可能长时间不返回，不能占用主线程阻塞退出。
        Task.detached { [weak self] in
            var samples: [String: Capacity] = [:]
            for probe in probes {
                if let capacity = VolumeStat.capacity(
                    volume: probe.volume,
                    devicePath: probe.devicePath,
                    previous: probe.previous
                ) {
                    samples[probe.devicePath] = capacity
                }
            }
            await self?.applyLiveCapacity(samples)
        }
    }

    private func applyLiveCapacity(_ samples: [String: Capacity]) {
        capacityRefreshInFlight = false
        guard let model, model.quitPhase == .idle else { return }
        let activities = capacityActivitySampler.activities(model.devices, samples: samples)
        if !activities.isEmpty {
            let now = Date()
            for (path, kind) in activities {
                activityTracker.note(kind, for: path, at: now)
            }
            syncMountedVolumes()
        }
        guard let next = CapacityRefresh.applying(model.devices, samples: samples) else { return }
        model.devices = next
        model.rememberNTFSDevices(next)
        TrayController.shared.reload()
    }

    private func updateActivityIndicator() {
        guard let model else { return }
        let activity = DeviceFleetStatus.Activity.tally(
            model.devices, ioDisks: model.sleepGuard.transferringDisks,
            copyingPaths: volumeCopies.copyingPaths, tracker: activityTracker
        )
        model.publishActivity(activity)
        scheduleActivityExpiry()
    }

    private func scheduleActivityExpiry() {
        activityExpiryTimer?.invalidate()
        activityExpiryTimer = nil
        guard let expiry = activityTracker.nextExpiry() else { return }
        let delay = max(expiry.timeIntervalSinceNow, 0.05)
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.syncMountedVolumes()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        activityExpiryTimer = timer
    }
}

extension AppModel {
    func activity(for device: NTFSDevice) -> DiskActivityKind {
        activityMonitor.activity(for: device)
    }

    func publishDiskActivity() {
        activityMonitor.syncMountedVolumes()
    }
}
