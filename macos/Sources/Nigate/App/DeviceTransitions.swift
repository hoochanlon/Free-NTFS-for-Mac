import Foundation

/// 挂载表在卸载、重挂之间可能暂时缺行。按分区保留卡片，不能冻结同盘其他分区。
@MainActor
final class DeviceTransitions {
    private var known: [String: NTFSDevice] = [:]
    // 分区回调或扫描可能先清掉卡片。短暂保留卷名，只用于随后整盘消失的提示，不回填设备列表。
    private var missing: [String: (device: NTFSDevice, until: ContinuousClock.Instant)] = [:]
    private var pins: [String: DeviceListPin.Pin] = [:]
    private var releaseSequence: [String: UInt64] = [:]

    var knownDevices: [NTFSDevice] { Array(known.values) }

    func remember(_ devices: [NTFSDevice]) {
        let livePaths = Set(devices.map(\.devicePath))
        let now = ContinuousClock.now
        missing = missing.filter { $0.value.until > now && !livePaths.contains($0.key) }
        for var device in devices {
            if device.volumeUuid?.isEmpty != false,
               let knownUUID = known[device.devicePath]?.volumeUuid {
                device.volumeUuid = knownUUID
            }
            if device.partitionUuid?.isEmpty != false,
               let knownUUID = known[device.devicePath]?.partitionUuid {
                device.partitionUuid = knownUUID
            }
            known[device.devicePath] = device
        }
        // 扫描和 /dev 都确认消失，才停止用已知信息回填。
        for path in known.keys where !livePaths.contains(path) {
            if !DiskSafety.deviceNodePresent(path) {
                DiskSafety.clearMountMarker(disk: path)
                if let device = known.removeValue(forKey: path) {
                    rememberMissing(device, at: now)
                }
            }
        }
    }

    private func rememberMissing(_ device: NTFSDevice, at now: ContinuousClock.Instant) {
        missing[device.devicePath] = (device, now + .seconds(3))
    }

    /// 分区事件只暂存，只有整盘事件才取走快照。当前卡片优先于上次扫描的同一分区。
    func disconnectedVolumes(
        bsdName: String, removed: [NTFSDevice], at now: ContinuousClock.Instant = .now
    ) -> [NTFSDevice] {
        missing = missing.filter { $0.value.until > now }
        for device in removed { rememberMissing(device, at: now) }
        guard DiskSafety.isWholeDisk("/dev/\(bsdName)") else { return [] }
        let volumes = missing.values.map(\.device).filter { $0.parentDisk == bsdName }
        for device in volumes { missing.removeValue(forKey: device.devicePath) }
        return volumes.sorted { $0.disk.localizedStandardCompare($1.disk) == .orderedAscending }
    }

    func replaceKnown(_ device: NTFSDevice) {
        known[device.devicePath] = device
    }

    func forget(_ path: String) {
        known.removeValue(forKey: path)
    }

    func forgetFormattedDisk(_ parent: String) {
        dropPins(onParent: parent)
        known = known.filter { $0.value.parentDisk != parent }
        missing = missing.filter { $0.value.device.parentDisk != parent }
    }

    func merge(_ scanned: [NTFSDevice], held: [NTFSDevice]) -> [NTFSDevice] {
        DeviceListPin.merge(scanned: scanned, held: held, pins: Array(pins.values))
    }

    func isPinned(_ path: String) -> Bool {
        pins[path] != nil
    }

    func pin(_ device: NTFSDevice, for action: DeviceAction) {
        let key = device.devicePath
        releaseSequence[key, default: 0] += 1
        switch action {
        case .eject, .format:
            dropPins(onParent: device.parentDisk)
        default:
            pins[key] = DeviceListPin.Pin(devicePath: key, parentDisk: device.parentDisk, action: action)
        }
    }

    func expectName(_ name: String, for path: String) {
        pins[path]?.expectedVolumeName = name
    }

    func dropPin(_ path: String) {
        releaseSequence[path, default: 0] += 1
        pins.removeValue(forKey: path)
    }

    func dropPins(onParent parent: String) {
        let keys = pins.compactMap { $0.value.parentDisk == parent ? $0.key : nil }
        for key in keys { dropPin(key) }
    }

    /// 保留一小段时间，挡住 DiskMonitor 排队过来的卸载空扫描。
    func scheduleRelease(_ path: String, after seconds: Double = 3) {
        guard isPinned(path) else { return }
        let seq = (releaseSequence[path] ?? 0) + 1
        releaseSequence[path] = seq
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard releaseSequence[path] == seq else { return }
            pins.removeValue(forKey: path)
        }
    }

    /// 同一设备路径可能已被另一分区复用，卷标和 UUID 必须与本次操作对应。
    func matches(_ scanned: [NTFSDevice], after action: DeviceAction, device: NTFSDevice) -> Bool {
        if action == .format {
            // GPT 重建后数据分区可能改号，也可能复用原路径。空扫描不能表示新卷已挂载。
            return scanned.contains { $0.parentDisk == device.parentDisk && !$0.needsMount }
        }
        let found = scanned.first { $0.devicePath == device.devicePath }
        if action == .eject { return found == nil }
        guard let found, found.disk == device.disk else { return false }
        if let uuid = device.volumeUuid, !uuid.isEmpty,
           let foundUUID = found.volumeUuid, foundUUID != uuid { return false }
        if let uuid = device.partitionUuid, !uuid.isEmpty,
           let foundUUID = found.partitionUuid, foundUUID != uuid { return false }
        switch action {
        case .mount:
            return found.isReadWrite
        case .restore, .repair:
            return found.isMounted && found.isReadOnly && !found.isUnmounted
        case .unmount:
            return found.isUnmounted || !found.isMounted
        case .rename:
            guard found.isMounted, !found.isUnmounted else { return false }
            guard let expected = pins[device.devicePath]?.expectedVolumeName, !expected.isEmpty else {
                return true
            }
            return found.volumeName == expected
        default:
            return true
        }
    }
}
