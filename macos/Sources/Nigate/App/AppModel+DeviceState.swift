import Foundation

extension AppModel {
    func rememberNTFSDevices(_ devices: [NTFSDevice]) {
        transitions.remember(devices)
    }

    /// 物理拔出时不等挂载表回读。残留的 FUSE 标记可能让全量扫描等到超时。
    func notePhysicalRemoval(bsdName: String) {
        guard quitPhase != .exiting else { return }
        let gone: (NTFSDevice) -> Bool = {
            DiskSafety.isRemovedByDisappearance(deviceDisk: $0.disk, disappearedBSDName: bsdName)
        }
        let removed = devices.filter(gone)
        let removedKnown = transitions.knownDevices.filter(gone)
        guard !removed.isEmpty || !removedKnown.isEmpty else { return }

        devices.removeAll(where: gone)
        for item in removed + removedKnown {
            transitions.forget(item.devicePath)
            DiskSafety.clearMountMarker(disk: item.disk)
            transitions.dropPin(item.devicePath)
            bottomProgress.removeDisappearedDevice(id: item.devicePath)
            clearBusy(item.devicePath)
            if !formatBusyDisks.contains(item.parentDisk) {
                clearBusy(item.parentDisk)
            }
        }
        if DiskSafety.isWholeDisk("/dev/\(bsdName)") {
            transitions.dropPins(onParent: bsdName)
        }
        autoMount.prune(devices: devices)
        publishBottomProgress()
        updateStatus()
        TrayController.shared.syncAfterAction()
        if quitPhase == .idle {
            sleepGuard.setMode(settings.sleepMode, disks: mountedWholeDisks())
        }
    }

    func isDeviceBusy(_ device: NTFSDevice) -> Bool {
        busyDisks.contains(device.devicePath) || busyDisks.contains(device.parentDisk)
    }

    /// 格式化和推出占用整盘，其余操作只占用单个分区。
    func markBusy(_ device: NTFSDevice, for action: DeviceAction) -> String {
        let key = action == .format || action == .eject ? device.parentDisk : device.devicePath
        if action == .format { formatBusyDisks.insert(key) }
        // 替换整个集合，确保界面收到状态变更。
        var next = busyDisks
        next.insert(key)
        busyDisks = next
        publishDiskActivity()
        return key
    }

    func clearBusy(_ key: String) {
        formatBusyDisks.remove(key)
        var next = busyDisks
        next.remove(key)
        busyDisks = next
        publishDiskActivity()
    }

    /// 操作成功后立刻改设备列表和托盘，避免等挂载表收敛期间仍显示旧状态。
    func applyOptimisticDeviceState(_ action: DeviceAction, _ device: NTFSDevice, renamedTo: String? = nil) {
        let match: (NTFSDevice) -> Bool = {
            $0.devicePath == device.devicePath || $0.disk == device.disk
        }
        switch action {
        case .mount:
            if let idx = devices.firstIndex(where: match) {
                devices[idx].isReadOnly = false
                devices[idx].isMounted = true
                devices[idx].isUnmounted = false
            }
        case .restore, .repair:
            if let idx = devices.firstIndex(where: match) {
                devices[idx].isReadOnly = true
                devices[idx].isMounted = true
                devices[idx].isUnmounted = false
            }
            if action == .restore {
                bottomProgress.remove(.restore, id: device.devicePath)
            }
        case .unmount:
            if let idx = devices.firstIndex(where: match) {
                devices[idx].isMounted = false
                devices[idx].isUnmounted = true
                devices[idx].isReadOnly = true
                devices[idx].volume = ""
                transitions.replaceKnown(devices[idx])
            }
            bottomProgress.remove(.unmount, id: device.devicePath)
        case .eject, .format:
            transitions.dropPins(onParent: device.parentDisk)
            devices.removeAll(where: match)
            transitions.forget(device.devicePath)
            if action == .eject {
                bottomProgress.remove(.eject, id: device.devicePath)
            }
        case .rename:
            let trimmed = renamedTo?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !trimmed.isEmpty, trimmed != device.volumeName,
                  let idx = devices.firstIndex(where: match) else { break }
            devices[idx].volumeName = trimmed
            transitions.replaceKnown(devices[idx])
            transitions.expectName(trimmed, for: device.devicePath)
        }
        rememberNTFSDevices(devices)
        updateStatus()
        TrayController.shared.syncAfterAction()
        if action == .mount {
            bottomProgress.remove(.remount, id: device.devicePath)
            bottomProgress.remove(.mount, id: device.devicePath)
        }
        publishBottomProgress()
    }
}
