import Foundation

/// 管理底部提示会话；调用方决定何时发布，以便批量变更保持原有时序。
struct BottomProgressSession {
    enum Operation {
        case remount, restore, mount, unmount, eject, format
    }

    private var session = BottomProgress.Session()

    /// 返回是否需要发布；空列表不触发发布，格式化始终触发发布。
    mutating func begin(_ operation: Operation, devices: [NTFSDevice]) -> Bool {
        let items: [BottomProgress.Item]
        switch operation {
        case .remount: items = BottomProgress.remountItems(from: devices)
        case .restore: items = BottomProgress.restoreItems(from: devices)
        case .mount: items = BottomProgress.mountItems(from: devices)
        case .unmount: items = BottomProgress.unmountItems(from: devices)
        case .eject: items = BottomProgress.ejectItems(from: devices)
        case .format:
            guard let device = devices.first else { return false }
            let name = device.volumeName.isEmpty ? device.disk : device.volumeName
            session = BottomProgress.insertingFormat(session, id: device.devicePath, name: name)
            return true
        }
        guard !items.isEmpty else { return false }
        switch operation {
        case .remount: session = BottomProgress.insertingRemounts(session, items)
        case .restore: session = BottomProgress.insertingRestores(session, items)
        case .mount: session = BottomProgress.insertingMounts(session, items)
        case .unmount: session = BottomProgress.insertingUnmounts(session, items)
        case .eject: session = BottomProgress.insertingEjects(session, items)
        case .format: break
        }
        return true
    }

    /// 只修改会话，不发布；调用方也可在一组修改完成后统一发布。
    mutating func remove(_ operation: Operation, id: String) {
        switch operation {
        case .remount: session = BottomProgress.removingRemount(session, id: id)
        case .restore: session = BottomProgress.removingRestore(session, id: id)
        case .mount: session = BottomProgress.removingMount(session, id: id)
        case .unmount: session = BottomProgress.removingUnmount(session, id: id)
        case .eject: session = BottomProgress.removingEject(session, id: id)
        case .format: session = BottomProgress.removingFormat(session, id: id)
        }
    }

    mutating func removeDisappearedDevice(id: String) {
        session = BottomProgress.removingDeviceAfterDisappearance(session, id: id)
    }

    func isFormatting(parentDisk: String) -> Bool {
        BottomProgress.isFormatting(session, parentDisk: parentDisk)
    }

    mutating func text(devices: [NTFSDevice], t: (String, [String: String]) -> String) -> String? {
        session = BottomProgress.droppingFinishedRemounts(session, devices: devices)
        session = BottomProgress.droppingFinishedRestores(session, devices: devices)
        session = BottomProgress.droppingFinishedMounts(session, devices: devices)
        session = BottomProgress.droppingFinishedUnmounts(session, devices: devices)
        session = BottomProgress.droppingFinishedEjects(session, devices: devices)
        return BottomProgress.text(BottomProgress.kind(session), t: t)
    }
}
