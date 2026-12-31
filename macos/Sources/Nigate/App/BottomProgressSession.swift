import Foundation

/// 管理操作进度会话；调用方决定何时发布，以便批量变更保持原有时序。
struct BottomProgressSession {
    typealias Operation = BottomProgress.Operation

    enum IslandTarget {
        case hidden
        case visible(identity: String, name: String)
    }

    private var session = BottomProgress.Session()

    // 同一条目可同时属于不同执行；隐藏其中一次不能影响另一次，也不能改变真实进度。
    private struct Entry: Hashable {
        let operation: Operation
        let id: String
    }
    private var owners: [Entry: [UUID?: IslandTarget]] = [:]

    /// 只有实际加入会话的条目才需要判定展示。nil owner 用于显式 begin/endProgress。
    mutating func begin(
        _ operation: Operation, devices: [NTFSDevice], owner: UUID? = nil,
        islandTarget: (String) -> IslandTarget = { _ in .hidden }
    ) -> Bool {
        let items: [BottomProgress.Item]
        switch operation {
        case .remount: items = BottomProgress.remountItems(from: devices)
        case .restore: items = BottomProgress.restoreItems(from: devices)
        case .repair: items = BottomProgress.repairItems(from: devices)
        case .mount: items = BottomProgress.mountItems(from: devices)
        case .unmount: items = BottomProgress.unmountItems(from: devices)
        case .eject: items = BottomProgress.ejectItems(from: devices)
        case .format:
            guard let device = devices.first else { return false }
            let name = device.volumeName.isEmpty ? device.disk : device.volumeName
            items = [BottomProgress.Item(id: device.devicePath, name: name)]
        }
        guard !items.isEmpty else { return false }
        for item in items {
            let entry = Entry(operation: operation, id: item.id)
            if owners[entry]?[owner] == nil {
                owners[entry, default: [:]][owner] = islandTarget(item.id)
            }
        }
        switch operation {
        case .remount: session = BottomProgress.insertingRemounts(session, items)
        case .restore: session = BottomProgress.insertingRestores(session, items)
        case .repair: session = BottomProgress.insertingRepairs(session, items)
        case .mount: session = BottomProgress.insertingMounts(session, items)
        case .unmount: session = BottomProgress.insertingUnmounts(session, items)
        case .eject: session = BottomProgress.insertingEjects(session, items)
        case .format: session = BottomProgress.insertingFormat(session, id: items[0].id, name: items[0].name)
        }
        return true
    }

    /// 一次执行拥有当前卷和队列中尚未处理的卷，等待输入时一起暂停。
    mutating func finish(owner: UUID) -> Bool {
        var changed = false
        for entry in owners.keys where owners[entry]?.removeValue(forKey: owner) != nil {
            // 共享条目即使还在，最后一个可见的执行也可能已经结束。
            changed = true
            if owners[entry]?.isEmpty == true {
                remove(entry.operation, id: entry.id)
            }
        }
        return changed
    }

    /// 设备已到达目标状态，不再保留任何队列对该条目的引用。
    mutating func remove(_ operation: Operation, id: String) {
        owners.removeValue(forKey: Entry(operation: operation, id: id))
        switch operation {
        case .remount: session = BottomProgress.removingRemount(session, id: id)
        case .restore: session = BottomProgress.removingRestore(session, id: id)
        case .repair: session = BottomProgress.removingRepair(session, id: id)
        case .mount: session = BottomProgress.removingMount(session, id: id)
        case .unmount: session = BottomProgress.removingUnmount(session, id: id)
        case .eject: session = BottomProgress.removingEject(session, id: id)
        case .format: session = BottomProgress.removingFormat(session, id: id)
        }
    }

    mutating func removeDisappearedDevice(id: String) {
        owners = owners.filter { $0.key.id != id || $0.key.operation == .format }
        session = BottomProgress.removingDeviceAfterDisappearance(session, id: id)
    }

    func isFormatting(parentDisk: String) -> Bool {
        BottomProgress.isFormatting(session, parentDisk: parentDisk)
    }

    // 从已清理完成项的会话取全部操作，不受底部文案优先级影响。
    var activeActions: Set<DeviceAction> {
        Set(BottomProgress.groups(session).compactMap { $0.items.isEmpty ? nil : $0.operation.action })
    }

    // 聚合仅影响灵动岛；状态栏继续按原顺序选取最高优先级的一组。
    func islandProgress(
        batches: [AppModel.BatchNotice] = [], t: (String, [String: String]) -> String
    ) -> DeviceNotice.Result? {
        var visible: [DeviceNotice.Result] = []
        for group in BottomProgress.groups(session) {
            var names: [String] = []
            var identities = Set<String>()
            for item in group.items {
                let entry = Entry(operation: group.operation, id: item.id)
                guard let targets = owners[entry] else { continue }
                for case let .visible(identity, name) in targets.values {
                    names.append(name)
                    identities.insert(identity)
                    break
                }
            }
            guard !names.isEmpty, let text = BottomProgress.islandText(group.kind(names), t: t) else { continue }
            let key = DeviceNotice.Key(action: group.operation.action, identities: identities, phase: .progress)
            let result = DeviceNotice.Result(text: text, key: key, isBatch: false)
            if group.operation == .format { return result }
            visible.append(result)
        }
        if batches.count + visible.count <= 1 { return batches.first?.progress ?? visible.first }
        // 单批用固定范围计算分母，混合任务只统计尚未处理的目标。
        let pending = batches.map {
            DeviceNotice.Key(action: $0.notice.action, identities: $0.remaining, phase: .progress)
        }
        return DeviceNotice.taskSummary(pending + visible.map(\.key), completed: false)
    }

    private(set) var publishedKind: BottomProgress.Kind?

    mutating func text(
        devices: [NTFSDevice], pendingEjections: Set<String> = [], t: (String, [String: String]) -> String
    ) -> String? {
        session = BottomProgress.droppingFinishedRemounts(session, devices: devices)
        session = BottomProgress.droppingFinishedRestores(session, devices: devices)
        session = BottomProgress.droppingFinishedMounts(session, devices: devices)
        session = BottomProgress.droppingFinishedUnmounts(session, devices: devices)
        session = BottomProgress.droppingFinishedEjects(session, devices: devices, pendingDisks: pendingEjections)
        publishedKind = BottomProgress.kind(session)
        return BottomProgress.text(publishedKind, t: t)
    }
}
