import Foundation

extension AppModel {
    func rememberNTFSDevices(_ devices: [NTFSDevice]) {
        transitions.remember(devices)
    }

    // DA 注册时会枚举已经连接的盘。首扫结束前只建立基线，重挂载也不借用插盘动画。
    func noteDiskArrival(_ parent: String) {
        guard DiskSafety.isWholeDisk("/dev/\(parent)"), didFinishDeviceScan, quitPhase == .idle,
              !formatBusyDisks.contains(parent), !bottomProgress.isFormatting(parentDisk: parent) else { return }
        if cardPresentation.holds[parent] != nil {
            releaseCards([parent], motion: nil)
        }
        cardPresentation.arrived(parent)
    }

    // 分区先消失时仅短暂保留不可交互的外观。若没有整盘回调，按普通分区变更静默更新。
    private func holdDisappearingCard(_ parent: String, confirmed: Bool = false) {
        guard didFinishDeviceScan, quitPhase == .idle, !formatBusyDisks.contains(parent),
              !bottomProgress.isFormatting(parentDisk: parent), cardPresentation.holds[parent] == nil,
              cardPresentation.cards.contains(where: { $0.parentDisk == parent }) else { return }
        if pendingEjections[parent] != nil {
            cardPresentation.hold(parent, until: .ejecting)
            return
        }
        if confirmed {
            cardPresentation.hold(parent, until: .confirmed)
            return
        }
        let token = UUID()
        cardPresentation.hold(parent, until: .awaitingDisk(token))
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard let self, self.cardPresentation.holds[parent] == .awaitingDisk(token) else { return }
            self.releaseCards([parent], motion: nil)
        }
    }

    // 扫描与整盘回调也可能乱序到达。卡片延迟不影响下游拿到的真实扫描结果。
    func publishScannedDevices(_ scanned: [NTFSDevice]) {
        let parents = Set(scanned.map(\.parentDisk))
        for card in deviceCards where !parents.contains(card.parentDisk) {
            holdDisappearingCard(card.parentDisk)
        }
        devices = scanned
        rememberNTFSDevices(scanned)
        // 操作回读也可能先于断开回调发现卷已消失，不能把尝试记录留给下一次连接。
        autoMount.prune(devices: scanned)
    }

    private func releaseCards(_ parents: Set<String>, motion: DeviceCardPresentation.Motion?) {
        guard !parents.isDisjoint(with: cardPresentation.holds.keys) else { return }
        objectWillChange.send()
        cardPresentation.release(parents)
        updateCardPresentation(removal: quitPhase == .idle ? motion : nil)
        TrayController.shared.updateResizeAvailability()
    }

    func finishEjectBatch(_ owner: UUID) {
        let parents = cardPresentation.holds.compactMap { $0.value == .batch(owner) ? $0.key : nil }
        releaseCards(Set(parents), motion: .eject)
    }

    /// 物理拔出时不等挂载表回读。残留的 FUSE 标记可能让全量扫描等到超时。
    func notePhysicalRemoval(bsdName: String, afterEject: Bool = false) {
        guard quitPhase != .exiting else { return }
        scanQueue.noteDisappearance(bsdName)
        let gone: (NTFSDevice) -> Bool = {
            DiskSafety.isRemovedByDisappearance(deviceDisk: $0.disk, disappearedBSDName: bsdName)
        }
        let removed = devices.filter(gone)
        let removedKnown = transitions.knownDevices.filter(gone)
        // 分区可能已全部被摘掉，仍需处理最后的整盘回调。
        let volumes = transitions.disconnectedVolumes(bsdName: bsdName, removed: removedKnown + removed)
        if !afterEject, quitPhase == .idle, !formatBusyDisks.contains(bsdName),
           let result = DeviceNotice.disconnected(volumes, in: devices) {
            if pendingEjections[bsdName] != nil {
                pendingEjections[bsdName]?.disconnect = result
            } else {
                publishDeviceResult(result)
            }
        }
        let parent = DiskSafety.parentDiskId(bsdName)
        let whole = DiskSafety.isWholeDisk("/dev/\(bsdName)")
        if whole {
            cardPresentation.cancelArrival(parent)
            if !afterEject { pendingEjections[parent]?.didDisconnect = true }
        }
        if !removed.isEmpty { holdDisappearingCard(parent, confirmed: whole) }
        // 即使分区回调已经摘完了真实卷，整盘确认仍要收起展示快照。
        defer {
            if whole, pendingEjections[parent] == nil, let hold = cardPresentation.holds[parent] {
                switch hold {
                case .batch: break // 批量操作最后统一补位。
                default: releaseCards([parent], motion: afterEject ? .eject : .disconnect)
                }
            }
        }
        guard !removed.isEmpty || !removedKnown.isEmpty else { return }

        devices.removeAll(where: gone)
        for item in removed + removedKnown {
            transitions.forget(item.devicePath)
            DiskSafety.clearMountMarker(disk: item.disk)
            transitions.dropPin(item.devicePath)
            if pendingEjections[item.parentDisk] == nil {
                bottomProgress.removeDisappearedDevice(id: item.devicePath)
            }
            // 回调可能先于命令返回。占用只能由登记它的任务在回读后释放。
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

    /// 整盘和分区互斥；不占用整盘的操作仍允许不同分区独立执行。
    func conflicts(_ action: DeviceAction, on device: NTFSDevice, except owner: UUID? = nil) -> Bool {
        func overlaps(_ keys: Set<String>) -> Bool {
            if keys.contains(device.parentDisk) || keys.contains(device.devicePath) { return true }
            return action.affectsWholeDisk && keys.contains { key in
                DiskSafety.parentDiskId(key) == device.parentDisk
            }
        }
        return overlaps(busyDisks) || deviceReservations.contains { id, keys in
            id != owner && overlaps(keys)
        }
    }

    var acceptsDeviceInput: Bool { quitPhase == .idle && !hasPresentedDialog }

    func canStart(_ action: DeviceAction, on device: NTFSDevice) -> Bool {
        acceptsDeviceInput && !conflicts(action, on: device)
    }

    func canStartBatch(_ action: DeviceAction) -> Bool {
        guard acceptsDeviceInput, let batch = DeviceBatch(action, devices: devices) else { return false }
        return !batch.targets.contains { conflicts(action, on: $0) }
    }

    /// 格式化和推出占用整盘，其余操作只占用单个分区。
    func markBusy(_ device: NTFSDevice, for action: DeviceAction) -> String {
        let key = action.busyKey(for: device)
        if action == .format {
            formatBusyDisks.insert(key)
            cardPresentation.cancelArrival(key)
            releaseCards([key], motion: nil)
        }
        if action == .eject { pendingEjections[key] = PendingEjection() }
        // 替换整个集合，确保界面收到状态变更。
        var next = busyDisks
        next.insert(key)
        busyDisks = next
        publishDiskActivity()
        return key
    }

    func finishEjection(on parent: String, succeeded: Bool, batch: UUID? = nil) {
        let pending = pendingEjections.removeValue(forKey: parent)
        if succeeded {
            // 单盘由紧随其后的乐观更新统一摘卡；批量等本轮全部结果再补位。
            if let batch { cardPresentation.hold(parent, until: .batch(batch)) }
        } else {
            releaseCards([parent], motion: pending?.didDisconnect == true ? .disconnect : nil)
            if quitPhase == .idle, let result = pending?.disconnect { publishDeviceResult(result) }
        }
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
        case .eject:
            // 成功推出也清理同盘其他分区和残留标记，但不再通知断开。
            bottomProgress.remove(.eject, id: device.devicePath)
            notePhysicalRemoval(bsdName: device.parentDisk, afterEject: true)
            return
        case .format:
            // 整盘已经重建，不能将旧分区或同盘其他卷的身份回填到新卷。
            transitions.forgetDisk(device.parentDisk)
            devices.removeAll { $0.parentDisk == device.parentDisk }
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
