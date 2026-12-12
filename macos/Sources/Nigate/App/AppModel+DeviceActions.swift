import Foundation

extension NTFSDevice {
    var confirmationName: String {
        let name = volumeName.split(whereSeparator: \.isNewline).joined(separator: " ")
        return name.isEmpty ? disk : name
    }

    var confirmationRow: String {
        let name = confirmationName
        return name == disk ? "• \(disk)" : "• \(name) (\(disk))"
    }

    var ejectConfirmationMessage: String {
        let warning = L10n.t("devices.ejectConfirmNote")
        guard !needsMount else { return warning }
        let hint = L10n.t("devices.ejectUnmountHint", [
            "name": confirmationName, "unmount": L10n.t("devices.unmount")
        ])
        return warning + "\n\n" + hint
    }

    func wholeDiskVolumeRows(in devices: [NTFSDevice]) -> [String] {
        // 推出和格式化都作用于整盘。选中的卷放在首行，同名卷按分区标识区分。
        let siblings = devices.filter { $0.parentDisk == parentDisk && $0.disk != disk }
        return [confirmationRow] + siblings.map(\.confirmationRow)
    }
}

extension AppModel {
    func perform(_ action: DeviceAction, on device: NTFSDevice, extra: String? = nil) {
        Task { await run(action, device, extra: extra) }
    }

    func runBatch(_ action: DeviceAction, title: String, symbol: String) {
        guard windowConfirm == nil, passwordSheet == nil,
              let batch = DeviceBatch(action, devices: devices) else { return }
        guard batch.requiresConfirmation(enabled: settings.confirmBatchActions) else {
            Task { await executeBatch(batch, title: title) }
            return
        }
        let prompt = L10n.t("devices.batchConfirm.\(action.rawValue)", ["count": String(batch.targets.count)])
        let volumes = batch.targets.map(\.confirmationRow)
        presentWindowConfirm(
            title: title,
            message: prompt,
            volumeRows: volumes,
            symbol: symbol,
            critical: action == .unmount || action == .eject,
            confirmTitle: L10n.t("dialog.confirm")
        ) { [weak self] in
            Task { await self?.executeBatch(batch, title: title) }
        }
    }

    private func executeBatch(_ batch: DeviceBatch, title: String) async {
        guard quitPhase == .idle else { return }
        guard let targets = batch.validatedTargets(in: devices) else {
            alert = AppAlert(title: title, message: L10n.t("devices.batchConfirm.changed"), kind: .warning)
            return
        }
        switch batch.action {
        case .mount, .restore, .unmount, .eject:
            beginActionProgress(batch.action, for: targets)
        default:
            return
        }
        for device in targets { await run(batch.action, device) }
    }

    func run(_ action: DeviceAction, _ device: NTFSDevice, extra: String? = nil) async {
        guard let device = await readyDevice(device, for: action) else { return }
        let busyKey = markBusy(device, for: action)
        transitions.pin(device, for: action)
        var busyReleased = false
        defer {
            if !busyReleased { clearBusy(busyKey) }
            endActionProgress(action, for: device)
            transitions.scheduleRelease(device.devicePath)
        }
        let service = MountService(backend: resolvedMountBackend()) { [weak self] key, params in
            guard let self else { throw AppError.cancelled }
            return try await self.askPassword(key, params)
        }
        do {
            try await execute(action, on: device, extra: extra, service: service)
            // 实际操作完成就解锁，不必等挂载表回读。
            clearBusy(busyKey)
            busyReleased = true
            applyOptimisticDeviceState(action, device, renamedTo: action == .rename ? extra : nil)
            let skipAuto = action == .restore || action == .reset
            await refreshDevicesAfterAction(action, device: device, applyAutoMount: !skipAuto)
        } catch AppError.cancelled {
            clearBusy(busyKey)
            busyReleased = true
            transitions.dropPin(device.devicePath)
            showToast(L10n.t("messages.cancelled"))
            await refreshDevices(applyAutoMount: false)
        } catch {
            clearBusy(busyKey)
            busyReleased = true
            transitions.dropPin(device.devicePath)
            alert = AppAlert(title: L10n.t("dialog.error"), message: deviceErrorMessage(error), kind: .error)
            // 单个分区失败后仍允许同盘其他分区继续自动转读写。
            await refreshDevices(applyAutoMount: action == .mount)
        }
    }

    private func execute(_ action: DeviceAction, on device: NTFSDevice, extra: String?, service: MountService) async throws {
        beginActionProgress(action, for: [device])
        switch action {
        case .mount:
            AutoMount.clearManualReadOnly(device, settings: &settings)
            persist()
            let mounted = try await service.mount(device)
            endActionProgress(action, for: device)
            showToast(mounted)
        case .unmount:
            showToast(try await service.unmount(device))
            endActionProgress(action, for: device)
        case .restore, .reset:
            AutoMount.markManualReadOnly(device, settings: &settings)
            autoMount.deferMounting(device)
            persist()
            if action == .restore {
                showToast(try await service.restore(device))
                endActionProgress(action, for: device)
            } else {
                showToast(try await service.reset(device))
            }
        case .repair:
            showToast(try await service.repair(device))
        case .rename:
            showToast(try await service.rename(device, to: extra ?? device.volumeName))
        case .format:
            let result = try await service.format(device)
            endActionProgress(action, for: device)
            showToast(result)
        case .eject:
            showToast(try await service.eject(device))
            endActionProgress(action, for: device)
        }
    }

    /// 批量还原、卸载和推出需要等前一个动作结束，再按最新的设备状态决定是否继续。
    private func readyDevice(_ original: NTFSDevice, for action: DeviceAction) async -> NTFSDevice? {
        var device = original
        if isDeviceBusy(device) {
            switch action {
            case .restore, .unmount, .eject:
                guard await waitUntilFree(device) else {
                    endActionProgress(action, for: device)
                    return nil
                }
                if let live = devices.first(where: {
                    $0.devicePath == original.devicePath || (action == .eject && $0.disk == original.disk)
                }) {
                    device = live
                } else if action == .eject {
                    endActionProgress(action, for: device)
                    return nil
                }
                if (action == .restore && !device.isReadWrite) || (action == .unmount && device.needsMount) {
                    endActionProgress(action, for: device)
                    return nil
                }
            case .mount:
                endActionProgress(action, for: device)
                return nil
            default:
                return nil
            }
        }
        // 自动挂载的上一轮可能已经将该分区转成读写。
        if action == .mount {
            if let live = devices.first(where: { $0.devicePath == original.devicePath || $0.disk == original.disk }) {
                device = live
            }
            if device.isReadWrite {
                endActionProgress(action, for: device)
                return nil
            }
        }
        return device
    }

    private func waitUntilFree(_ device: NTFSDevice, tries: Int = 200) async -> Bool {
        var waited = 0
        while isDeviceBusy(device), waited < tries {
            try? await Task.sleep(nanoseconds: 150_000_000)
            waited += 1
        }
        return !isDeviceBusy(device)
    }

    private func deviceErrorMessage(_ error: Error) -> String {
        if NTFSMountIssue.isUnclean(error) {
            return L10n.t("messages.mountUnclean")
        }
        if let app = error as? AppError, case .unmountNotPermitted = app {
            return L10n.t("messages.unmountNotPermitted")
        }
        // 旧路径仍可能抛 AppError.failed("umount: ... Operation not permitted")。
        if VolumeUnmount.classify(error.localizedDescription) == .notPermitted {
            return L10n.t("messages.unmountNotPermitted")
        }
        guard let app = error as? AppError, let code = app.code else { return error.localizedDescription }
        let detailMessages = [
            ("REPAIR_UNMOUNT_FAILED:", "messages.repairUnmountFailed"),
            ("REPAIR_FILESYSTEM_FAILED:", "messages.repairFilesystemFailed"),
            ("REPAIR_REMOUNT_FAILED:", "messages.repairRemountFailed"),
            ("RENAME_UNMOUNT_FAILED:", "messages.renameUnmountFailed"),
            ("RENAME_REMOUNT_FAILED:", "messages.renameRemountFailed")
        ]
        for (prefix, key) in detailMessages where code.hasPrefix(prefix) {
            return L10n.t(key, ["error": String(code.dropFirst(prefix.count))])
        }
        if code.hasPrefix("RENAME_LABEL_FAILED:") {
            // 脏卷导致写标失败时，引导用户在 Windows 上进行磁盘检查。
            return L10n.t("messages.renameFailedNeedChkdsk")
        }
        switch code {
        case "RENAME_INVALID_NAME": return L10n.t("messages.renameInvalidName")
        case "RENAME_TOOL_MISSING": return L10n.t("messages.renameToolMissing")
        case "FORMAT_NOT_ALLOWED": return L10n.t("messages.formatNotAllowed")
        case "FORMAT_TOOL_MISSING": return L10n.t("messages.formatToolMissing")
        default: return code
        }
    }

    private func beginActionProgress(_ action: DeviceAction, for targets: [NTFSDevice]) {
        for operation in progressOperations(for: action) { beginProgress(operation, for: targets) }
    }

    private func endActionProgress(_ action: DeviceAction, for device: NTFSDevice) {
        for operation in progressOperations(for: action) { endProgress(operation, for: device) }
    }

    private func progressOperations(for action: DeviceAction) -> [BottomProgressSession.Operation] {
        switch action {
        case .mount: [.remount, .mount]
        case .restore: [.restore]
        case .unmount: [.unmount]
        case .eject: [.eject]
        case .format: [.format]
        case .reset, .repair, .rename: []
        }
    }
}
