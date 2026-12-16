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
    private lazy var volumeFiles = VolumeFileMonitor { [weak self] volume, kind in
        Task { @MainActor in
            self?.noteFileActivity(on: volume, kind: kind)
        }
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
        volumeFiles.watch([])
    }

    func syncMountedVolumes() {
        guard let model else { return }
        let busy = Set(model.devices.filter(model.isDeviceBusy).map(\.devicePath))
        capacityActivitySampler.forget(busy)
        capacityActivitySampler.keepDevices(Set(model.devices.map(\.devicePath)))
        let mounted = model.devices.filter { $0.isMounted && !$0.isUnmounted && !model.isDeviceBusy($0) }
        let mountedPaths = Set(mounted.map(\.devicePath))
        activityTracker.keepMounted(mountedPaths)
        capacityActivitySampler.keepMounted(mountedPaths)
        let paths = mounted.map(\.volume).filter { $0.hasPrefix("/") && $0 != "/" }
        let watching = model.quitPhase == .idle ? Set(paths) : []
        volumeCopies.watch(watching)
        volumeFiles.watch(watching)
        updateActivityIndicator()
    }

    private func noteFileActivity(on volume: String, kind: DiskActivityKind) {
        guard let model, model.quitPhase == .idle, kind != .idle else { return }
        let now = Date()
        var noted = false
        for device in model.devices where device.volume == volume && device.isMounted && !device.isUnmounted {
            guard !model.isDeviceBusy(device) else { continue }
            activityTracker.note(kind, for: device.devicePath, at: now)
            noted = true
        }
        if noted { updateActivityIndicator() }
    }

    private func refreshLiveCapacity() {
        guard let model, model.quitPhase == .idle, !capacityRefreshInFlight, !model.isScanningDevices else { return }
        let probes = model.devices.compactMap { device -> CapacityProbe? in
            guard device.isMounted, !device.isUnmounted, !device.volume.isEmpty,
                  !model.isDeviceBusy(device),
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
        // 扫描窗口里的 statfs / diskutil 会碰到每块盘，不能记成用户活动。
        if model.isScanningDevices { return }
        let live = model.devices.filter { $0.isMounted && !$0.isUnmounted && !model.isDeviceBusy($0) }
        let trusted = Dictionary(uniqueKeysWithValues: live.compactMap { device -> (String, Capacity)? in
            guard let capacity = samples[device.devicePath] else { return nil }
            return (device.devicePath, capacity)
        })
        let activities = capacityActivitySampler.activities(live, samples: trusted)
        if !activities.isEmpty {
            let now = Date()
            for (path, kind) in activities {
                activityTracker.note(kind, for: path, at: now)
            }
            syncMountedVolumes()
        }
        guard let next = CapacityRefresh.applying(model.devices, samples: trusted) else { return }
        model.devices = next
        model.rememberNTFSDevices(next)
        TrayController.shared.reload()
    }

    private func updateActivityIndicator() {
        guard let model else { return }
        let activity = DeviceFleetStatus.ActivitySnapshot(
            model.devices,
            ioDisks: model.isScanningDevices ? [] : model.sleepGuard.activeDisks,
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
    func publishDiskActivity() {
        activityMonitor.syncMountedVolumes()
    }
}
