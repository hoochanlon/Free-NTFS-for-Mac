import Foundation

/// 只负责卡片展示。已消失的卷立即退出 devices，快照不能参与操作、扫描或自动挂载。
struct DeviceCardPresentation {
    enum Motion: Equatable { case arrival, eject, disconnect, crossfade }
    enum Hold: Equatable {
        case confirmed
        case awaitingDisk(UUID)
        case ejecting
        case batch(UUID)
    }

    private(set) var cards: [DeviceFleetStatus.Card] = []
    private(set) var holds: [String: Hold] = [:]
    private(set) var revision: UInt64 = 0
    private(set) var motion: Motion?
    private var arrivals: [String: ContinuousClock.Instant] = [:]

    mutating func arrived(_ parent: String, now: ContinuousClock.Instant = .now) {
        // 非 NTFS 盘可能永远不会生成卡片。不能把这一次连接借给很久以后的同号盘。
        arrivals = arrivals.filter { $0.value > now }
        guard !cards.contains(where: { $0.parentDisk == parent }) else { return }
        arrivals[parent] = now + .seconds(5)
    }

    mutating func cancelArrival(_ parent: String) {
        arrivals.removeValue(forKey: parent)
    }

    mutating func hold(_ parent: String, until reason: Hold) {
        guard cards.contains(where: { $0.parentDisk == parent }) else { return }
        holds[parent] = reason
    }

    mutating func release(_ parents: Set<String>) {
        for parent in parents { holds.removeValue(forKey: parent) }
    }

    mutating func update(
        _ live: [DeviceFleetStatus.Card], removal: Motion? = nil, now: ContinuousClock.Instant = .now
    ) {
        let before = Set(cards.map(\.parentDisk))
        var next = live
        if !holds.isEmpty {
            // 同盘先后收到几个分区事件时，不把原来的整盘卡拆成单卷卡。
            next.removeAll { holds[$0.parentDisk] != nil }
            for (index, card) in cards.enumerated() where holds[card.parentDisk] != nil {
                next.insert(card, at: min(index, next.count))
            }
        }
        cards = next
        let after = Set(next.map(\.parentDisk))
        guard before != after else { return }
        let inserted = after.subtracting(before)
        let joined = inserted.contains { (arrivals[$0] ?? now) > now }
        for parent in inserted { cancelArrival(parent) }
        // 只为整盘事件生成一次动画信号，不按卷、排序、容量或挂载状态触发。
        let change: Motion? = joined ? .arrival : removal
        guard let change else {
            motion = nil
            return
        }
        motion = before.isEmpty || after.isEmpty ? .crossfade : change
        revision &+= 1
    }
}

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
            if device.mediaID == nil { device.mediaID = known[device.devicePath]?.mediaID }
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

    func forgetDisk(_ parent: String) {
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
        if action == .eject { return !scanned.contains { $0.parentDisk == device.parentDisk } }
        let found = scanned.first { $0.devicePath == device.devicePath }
        guard let found, found.disk == device.disk else { return false }
        if let id = device.mediaID, id != found.mediaID { return false }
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
