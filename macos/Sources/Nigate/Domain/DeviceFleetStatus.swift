import Foundation

/// 设备列表对外状态。标题文案、标题圆点、托盘圆点共用这一份计数。
/// 已卸载不是只读：未挂载卷的 isReadOnly 只是占位，不能拿来上色或计数。
enum DeviceFleetStatus: Equatable {
    /// 没有已挂载设备。列表空，或只剩已卸载。
    case ready
    case allReadWrite
    case allReadOnly
    case mixed
    /// 有已卸载，已挂载里只有读写。圆点左绿右灰。
    case readWriteUnmounted
    /// 有已卸载，已挂载的都是只读。圆点左橙右灰。
    case readOnlyUnmounted
    /// 读写、只读、已卸载同时在场。圆点左绿、中橙、右灰。
    case mixedUnmounted

    /// 圆点色块。从左到右固定为读写、只读、已卸载，只保留在场的。
    /// 等宽，不按数量切：8px 上少数派会缩成一条缝。
    enum Tone: Equatable {
        case readWrite, readOnly, unmounted
    }

    /// 只看列表中的卷归属，卸载但仍在列表中的卷也算同盘。
    /// 仅一块 NTFS、但整盘还有其他数据分区时，也当成同盘组，好显示混合提示。
    static func sharedParentDisks(in devices: [NTFSDevice]) -> Set<String> {
        let groups = Dictionary(grouping: devices, by: \.parentDisk)
        return Set(groups.compactMap { disk, volumes in
            DiskGroup(disk: disk, volumes: volumes).isCollapsible ? disk : nil
        })
    }

    /// 只供列表显示，不能把整盘卡片当成可挂载的分区。
    enum Card: Identifiable {
        case volume(NTFSDevice)
        case disk(DiskGroup)

        // 顶层每块物理盘只有一张卡。后到的分区可能把单卷变成卷组，不能当作重新插盘。
        var parentDisk: String {
            switch self {
            case .volume(let device): device.parentDisk
            case .disk(let group): group.disk
            }
        }

        var id: String {
            switch self {
            case .volume(let device): device.devicePath
            case .disk(let group): group.disk
            }
        }
    }

    struct DiskGroup {
        let disk: String
        let volumes: [NTFSDevice]
        let isCollapsed: Bool

        init(disk: String, volumes: [NTFSDevice], isCollapsed: Bool = false) {
            self.disk = disk
            self.volumes = volumes
            self.isCollapsed = isCollapsed
        }

        var isMixed: Bool {
            volumes.contains { $0.diskLayout?.isMixed == true }
        }

        var isCollapsible: Bool { volumes.count > 1 || isMixed }

        var wholeDiskBytes: Int64? {
            volumes.lazy.compactMap(\.wholeDiskBytes).first { $0 > 0 }
        }

        /// 盘头只为混合盘列出格式；同盘各卷可能携带相同的布局，按首次出现顺序去重。
        var filesystemLabels: [String] {
            guard isMixed else { return [] }
            var labels = ["NTFS"]
            var seen: Set<String> = ["ntfs"]
            for volume in volumes {
                guard let layout = volume.diskLayout else { continue }
                for label in layout.neighborFilesystemLabels where seen.insert(label.lowercased()).inserted {
                    labels.append(label)
                }
            }
            return labels
        }

        /// 混合盘列出格式；多个 NTFS 卷再加 Volumes，不要和文件系统名混在一起。
        func headerBadges(volumeLabel: String) -> [String] {
            var labels = isMixed ? filesystemLabels : []
            if volumes.count > 1 { labels.append(volumeLabel) }
            return labels
        }

        /// 只能报告这些 NTFS 卷自己的使用率，未列出的分区不是可用空间。
        var ntfsCapacity: Capacity? {
            var total: Int64 = 0
            var used: Int64 = 0
            for volume in volumes {
                guard volume.isMounted, !volume.isUnmounted, let capacity = volume.capacity,
                      capacity.total > 0, capacity.total <= Int64.max - total,
                      (0...capacity.total).contains(capacity.used) else { return nil }
                total += capacity.total
                used += capacity.used
            }
            guard total > 0 else { return nil }
            return Capacity(total: total, used: used, available: total - used)
        }
    }

    /// 始终返回顶层卡片。展开只改变组内卷的可见性，不改变整盘的位置和标识。
    static func cards(in devices: [NTFSDevice], collapsed: Set<String>) -> [Card] {
        var groups = Dictionary(grouping: devices, by: \.parentDisk)
        return devices.compactMap { device in
            let disk = device.parentDisk
            // 按首卷占位，即使手动排序把不同盘的卷交错排列，也只取一次整组。
            guard let volumes = groups.removeValue(forKey: disk) else { return nil }
            let group = DiskGroup(disk: disk, volumes: volumes, isCollapsed: collapsed.contains(disk))
            return group.isCollapsible ? .disk(group) : .volume(device)
        }
    }

    /// 排序只影响卡片，不改扫描结果和批量操作的执行顺序。
    enum CardOrder {
        // 分区 UUID 不依赖挂载状态。克隆盘可能同 UUID，此时用当前设备路径区分。
        private static func keys(for devices: [NTFSDevice]) -> [String] {
            let ids = devices.map { device in
                if let uuid = device.partitionUuid, !uuid.isEmpty { return "partition:\(uuid)" }
                return "volume:\(device.identity)"
            }
            let groups = Dictionary(grouping: ids, by: { $0 })
            return zip(devices, ids).map { device, id in
                groups[id]?.count == 1 ? id : "\(id):\(device.devicePath)"
            }
        }

        static func apply(_ order: [String], to devices: [NTFSDevice]) -> [NTFSDevice] {
            guard !order.isEmpty else { return devices }
            let ranks = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: min)
            // 稳定排序让未排过序的新卷仍按扫描顺序出现在末尾。
            return zip(devices, keys(for: devices)).sorted {
                ranks[$0.1, default: .max] < ranks[$1.1, default: .max]
            }.map(\.0)
        }

        static func moving(
            _ source: String, to target: String, in cards: [Card], keeping order: [String]
        ) -> [String]? {
            guard source != target else { return nil }
            let from = cards.firstIndex { $0.id == source }
            let to = cards.firstIndex { $0.id == target }
            if let from, let to {
                // 顶层移动整张卡，展开的盘也带走所有子卷。
                var rows = cards
                let moved = rows.remove(at: from)
                rows.insert(moved, at: to)
                return merging(keys(for: volumes(in: rows)), into: order)
            }

            guard from == nil, to == nil else { return nil }
            for case .disk(let group) in cards where !group.isCollapsed {
                guard let start = group.volumes.firstIndex(where: { $0.devicePath == source }),
                      let end = group.volumes.firstIndex(where: { $0.devicePath == target }) else { continue }
                var siblings = group.volumes
                let moved = siblings.remove(at: start)
                siblings.insert(moved, at: end)

                // 先按全部在线卷区分跨盘克隆，再只替换本组的槽位。
                let devices = volumes(in: cards)
                let online = keys(for: devices)
                let byPath = Dictionary(uniqueKeysWithValues: zip(devices.map(\.devicePath), online))
                let reordered = siblings.compactMap { byPath[$0.devicePath] }
                // 补齐尚未排过序的卷，避免首次组内拖动把整盘提到最前。
                return merging(reordered, into: order + online)
            }
            return nil
        }

        private static func volumes(in cards: [Card]) -> [NTFSDevice] {
            cards.flatMap { card -> [NTFSDevice] in
                switch card {
                case .volume(let device): [device]
                case .disk(let group): group.volumes
                }
            }
        }

        /// 只替换参与排序的卷，保留离线卷和未参与排序的其他盘的槽位。
        private static func merging(_ reordered: [String], into order: [String]) -> [String] {
            let participating = Set(reordered)
            var next = reordered.makeIterator()
            var seen = Set<String>()
            var result = order.filter { seen.insert($0).inserted }.compactMap { key in
                participating.contains(key) ? next.next() : key
            }
            result.append(contentsOf: next)
            return result
        }
    }

    struct Counts: Equatable {
        var readWrite: Int
        var readOnly: Int
        var unmounted: Int

        var mounted: Int { readWrite + readOnly }

        /// 标题栏和托盘面板的行位置固定；菜单栏小圆点仍只显示在场的状态。
        var rows: [(tone: Tone, count: Int)] {
            [(.unmounted, unmounted), (.readOnly, readOnly), (.readWrite, readWrite)]
        }

        static func tally(_ devices: [NTFSDevice]) -> Counts {
            devices.reduce(into: Counts(readWrite: 0, readOnly: 0, unmounted: 0)) { counts, device in
                if device.isUnmounted || !device.isMounted {
                    counts.unmounted += 1
                } else if device.isReadOnly {
                    counts.readOnly += 1
                } else {
                    counts.readWrite += 1
                }
            }
        }
    }

    /// 卷卡、折叠卡和顶部统计共用同一次采样。整盘信号不能随意分配给某个分区。
    struct ActivitySnapshot: Equatable {
        private var generalActivityPaths: Set<String> = []
        private var deletions: Set<String> = []
        private var diskOnly: Set<String> = []
        /// 整盘 I/O 仍无法点名分区时，按该盘已挂载的 NTFS 卷计数，不把整盘算成 1。
        private var diskOnlyVolumes = 0

        var counts: Activity {
            Activity(generalActivity: generalActivityPaths.count + diskOnlyVolumes, deleting: deletions.count)
        }

        func kind(for device: NTFSDevice) -> DiskActivityKind {
            guard device.isMounted, !device.isUnmounted else { return .idle }
            if deletions.contains(device.devicePath) { return .deleting }
            // 整盘 I/O 不贴给某一个分区；展开后兄弟卡一起亮，避免信号只留在顶部计数里。
            if generalActivityPaths.contains(device.devicePath) || diskOnly.contains(device.parentDisk) {
                return .generalActivity
            }
            return .idle
        }

        // 菜单栏按挂载状态分色。只能定位到整盘时，不能把活动归给某个具体分区。
        func hasGeneralActivityOnVolumeOrDisk(_ device: NTFSDevice) -> Bool {
            device.isMounted && !device.isUnmounted &&
                (generalActivityPaths.contains(device.devicePath) || diskOnly.contains(device.parentDisk))
        }

        func kind(for group: DiskGroup) -> DiskActivityKind {
            if diskOnly.contains(group.disk) { return .generalActivity }
            return DiskActivity.merge(group.volumes.map { kind(for: $0) })
        }

        init() {}

        init(
            _ devices: [NTFSDevice], ioDisks: Set<String>, copyingPaths: Set<String>,
            tracker: DiskActivityTracker, at now: Date = Date()
        ) {
            let mounted = devices.filter { $0.isMounted && !$0.isUnmounted }
            for (disk, volumes) in Dictionary(grouping: mounted, by: \.parentDisk) {
                var identified = false
                for device in volumes {
                    let path = device.devicePath
                    let kind = tracker.kind(for: path, at: now)
                    if kind == .deleting {
                        deletions.insert(path)
                    } else if kind == .generalActivity || copyingPaths.contains(device.volume) {
                        generalActivityPaths.insert(path)
                    } else {
                        continue
                    }
                    identified = true
                }
                guard !identified, ioDisks.contains(disk) else { continue }
                if volumes.count == 1 {
                    generalActivityPaths.insert(volumes[0].devicePath)
                } else {
                    diskOnly.insert(disk)
                    diskOnlyVolumes += volumes.count
                }
            }
        }
    }

    struct Activity: Equatable {
        let generalActivity: Int
        let deleting: Int

        static func tally(
            _ devices: [NTFSDevice], ioDisks: Set<String>, copyingPaths: Set<String>,
            tracker: DiskActivityTracker, at now: Date = Date()
        ) -> Activity {
            ActivitySnapshot(devices, ioDisks: ioDisks, copyingPaths: copyingPaths, tracker: tracker, at: now).counts
        }

        var kind: DiskActivityKind {
            if deleting > 0 { return .deleting }
            return generalActivity > 0 ? .generalActivity : .idle
        }

        var mixedLines: [(text: String, kind: DiskActivityKind)] {
            guard generalActivity > 0, deleting > 0 else { return [] }
            return [
                (L10n.t("status.devicesActive", ["count": String(generalActivity)]), .generalActivity),
                (L10n.t("status.devicesDeleting", ["count": String(deleting)]), .deleting)
            ]
        }

        var text: String? {
            if generalActivity > 0 && deleting > 0 {
                return L10n.t("status.devicesActiveMixed", [
                    "generalActivity": String(generalActivity), "deleting": String(deleting)
                ])
            }
            if deleting > 0 { return L10n.t("status.devicesDeleting", ["count": String(deleting)]) }
            if generalActivity > 0 { return L10n.t("status.devicesActive", ["count": String(generalActivity)]) }
            return nil
        }
    }

    init(devices: [NTFSDevice]) {
        self.init(counts: Counts.tally(devices))
    }

    init(counts: Counts) {
        switch (counts.readWrite > 0, counts.readOnly > 0, counts.unmounted > 0) {
        case (false, false, _):
            self = .ready
        case (true, false, false):
            self = .allReadWrite
        case (false, true, false):
            self = .allReadOnly
        case (true, true, false):
            self = .mixed
        case (true, false, true):
            self = .readWriteUnmounted
        case (false, true, true):
            self = .readOnlyUnmounted
        case (true, true, true):
            self = .mixedUnmounted
        }
    }

    var tones: [Tone] {
        switch self {
        case .ready: [.unmounted]
        case .allReadWrite: [.readWrite]
        case .allReadOnly: [.readOnly]
        case .mixed: [.readWrite, .readOnly]
        case .readWriteUnmounted: [.readWrite, .unmounted]
        case .readOnlyUnmounted: [.readOnly, .unmounted]
        case .mixedUnmounted: [.readWrite, .readOnly, .unmounted]
        }
    }

    /// 两种并存只报需要留意的部分。三种都在时，文案必须把绿橙灰都点名，否则圆点对不上。
    static func text(devices: [NTFSDevice]) -> String {
        text(counts: Counts.tally(devices))
    }

    static func text(counts: Counts) -> String {
        if counts.readWrite > 0, counts.readOnly > 0, counts.unmounted > 0 {
            return L10n.t("status.devicesMixedUnmounted", [
                "readWrite": "\(counts.readWrite)",
                "readOnly": "\(counts.readOnly)",
                "unmounted": "\(counts.unmounted)"
            ])
        }
        if counts.readOnly > 0, counts.unmounted > 0 {
            return L10n.t("status.devicesReadOnlyUnmounted", [
                "readOnly": "\(counts.readOnly)",
                "unmounted": "\(counts.unmounted)"
            ])
        }
        if counts.unmounted > 0 {
            return L10n.t("status.devicesUnmounted", ["count": "\(counts.unmounted)"])
        }
        if counts.readOnly > 0 {
            return L10n.t("status.devicesReadOnly", ["count": "\(counts.readOnly)"])
        }
        return L10n.t("status.devicesReady", ["count": "\(counts.readWrite)"])
    }
}
