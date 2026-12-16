import Foundation

/// 管理操作进度会话；调用方决定何时发布，以便批量变更保持原有时序。
struct BottomProgressSession {
    enum Operation {
        case remount, restore, repair, mount, unmount, eject, format
    }

    private var session = BottomProgress.Session()

    // 批量队列可能和另一个操作包含同一卷；一个队列暂停或结束不能摘掉另一个的提示。
    private struct Entry: Hashable {
        let operation: Operation
        let id: String
    }
    private var owners: [Entry: Set<UUID?>] = [:]

    /// 返回是否需要发布；空列表不触发发布，格式化始终触发发布。
    mutating func begin(_ operation: Operation, devices: [NTFSDevice], owner: UUID? = nil) -> Bool {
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
            owners[Entry(operation: operation, id: item.id), default: []].insert(owner)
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
        for entry in owners.keys where owners[entry]?.contains(owner) == true {
            owners[entry]?.remove(owner)
            if owners[entry]?.isEmpty == true {
                remove(entry.operation, id: entry.id)
                changed = true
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
        var actions = Set<DeviceAction>()
        if !session.mount.isEmpty || !session.remountRW.isEmpty { actions.insert(.mount) }
        if !session.restoreRO.isEmpty { actions.insert(.restore) }
        if !session.repair.isEmpty { actions.insert(.repair) }
        if !session.unmount.isEmpty { actions.insert(.unmount) }
        if !session.eject.isEmpty { actions.insert(.eject) }
        if !session.format.isEmpty { actions.insert(.format) }
        return actions
    }

    private(set) var publishedKind: BottomProgress.Kind?

    mutating func text(devices: [NTFSDevice], t: (String, [String: String]) -> String) -> String? {
        session = BottomProgress.droppingFinishedRemounts(session, devices: devices)
        session = BottomProgress.droppingFinishedRestores(session, devices: devices)
        session = BottomProgress.droppingFinishedMounts(session, devices: devices)
        session = BottomProgress.droppingFinishedUnmounts(session, devices: devices)
        session = BottomProgress.droppingFinishedEjects(session, devices: devices)
        publishedKind = BottomProgress.kind(session)
        return BottomProgress.text(publishedKind, t: t)
    }
}
