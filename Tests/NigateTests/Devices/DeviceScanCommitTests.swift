import Combine
import XCTest
@testable import Nigate

final class DeviceScanCommitTests: XCTestCase {
    func testScanDistinguishesEmptySnapshotFromFailedProbe() throws {
        let mount = ShellResult(stdout: "/dev/disk3s3s1 on / (apfs, local, read-only)\n", stderr: "", status: 0)
        let list = ShellResult(stdout: "/dev/disk0 (internal, physical):\n", stderr: "", status: 0)
        XCTAssertTrue(try DeviceScanner.validatedMounts(mount: mount, list: list).isEmpty)
        for invalid in [ShellResult(stdout: "", stderr: "", status: 0),
                        ShellResult(stdout: mount.stdout + list.stdout, stderr: "", status: 1)] {
            XCTAssertThrowsError(try DeviceScanner.validatedMounts(mount: invalid, list: list)) {
                XCTAssertEqual($0 as? DeviceScanner.Probe, .mount)
            }
            XCTAssertThrowsError(try DeviceScanner.validatedMounts(mount: mount, list: invalid)) {
                XCTAssertEqual($0 as? DeviceScanner.Probe, .diskList)
            }
        }
    }

    func testConfirmStillPublishesDeviceCards() {
        XCTAssertEqual(DeviceScanCommit.decide(.confirming), .publishWithoutSideEffects)
        XCTAssertTrue(DeviceScanCommit.decide(.confirming).allowsScan)
    }

    func testIdlePublishesAndContinues() {
        XCTAssertEqual(DeviceScanCommit.decide(.idle), .publish)
        XCTAssertTrue(DeviceScanCommit.decide(.idle).allowsScan)
    }

    func testExitDropsTheScan() {
        XCTAssertEqual(DeviceScanCommit.decide(.exiting), .drop)
        XCTAssertFalse(DeviceScanCommit.decide(.exiting).allowsScan)
    }

    func testConfirmDoesNotShowEmptyBeforeFirstScan() {
        XCTAssertEqual(
            DeviceListAppearance.decide(
                deviceCount: 0,
                isScanning: false,
                didFinish: false,
                rescanPending: false,
                quitPhase: .confirming
            ),
            .scanning
        )
    }

    func testConfirmWithPendingRescanStaysScanning() {
        XCTAssertEqual(
            DeviceListAppearance.decide(
                deviceCount: 0,
                isScanning: false,
                didFinish: true,
                rescanPending: true,
                quitPhase: .confirming
            ),
            .scanning
        )
    }

    func testIdleEmptyAfterScanShowsEmpty() {
        XCTAssertEqual(
            DeviceListAppearance.decide(
                deviceCount: 0,
                isScanning: false,
                didFinish: true,
                rescanPending: false,
                quitPhase: .idle
            ),
            .empty
        )
    }

    func testCardsWinOverQuitConfirm() {
        XCTAssertEqual(
            DeviceListAppearance.decide(
                deviceCount: 2,
                isScanning: false,
                didFinish: true,
                rescanPending: true,
                quitPhase: .confirming
            ),
            .cards
        )
    }
}

@MainActor
final class DeviceOperationCoordinationTests: XCTestCase {
    // 假节点必定在服务的路径校验处失败，测试不调用真实 diskutil 或授权窗口。
    private func device(_ disk: String, mounted: Bool = true) -> NTFSDevice {
        NTFSDevice(
            disk: disk, devicePath: "/mock/\(disk)", volume: "", volumeName: disk, volumeUuid: "id-\(disk)",
            isReadOnly: true, options: "", isMounted: mounted, isUnmounted: !mounted, canFormat: true, capacity: nil
        )
    }

    private func makeModel(_ devices: [NTFSDevice]) -> AppModel {
        var settings = AppSettings(language: L10n.language)
        settings.confirmBatchActions = false
        settings.applySleepMode(.off)
        let model = AppModel(settings: settings, saveSettings: { _ in })
        model.devices = devices
        model.scanQueue.scanner = { _ in
            XCTFail("不应启动扫描")
            return []
        }
        return model
    }

    private func waitForRelease(_ model: AppModel) async {
        let released = expectation(description: "释放全部预留")
        let subscription = model.$deviceReservations.first(where: { $0.isEmpty }).sink { _ in released.fulfill() }
        defer { subscription.cancel() }
        await fulfillment(of: [released], timeout: 2)
        XCTAssertTrue(model.busyDisks.isEmpty)
        XCTAssertTrue(model.pendingEjections.isEmpty)
        XCTAssertTrue(model.operationRing.actions.isEmpty)
        XCTAssertFalse(model.scanQueue.occupied)
    }

    func testWholeDiskAndPartitionExcludeEachOtherInBothDirections() {
        var a = device("disk901s1"), b = device("disk901s2")
        // 仅检查预留范围，不执行命令。使用真实节点格式检查分区到整盘的映射。
        a.devicePath = "/dev/\(a.disk)"
        b.devicePath = "/dev/\(b.disk)"
        let other = device("disk9010s1")
        let model = makeModel([a, b, other])
        for single in [DeviceAction.mount, .restore, .unmount, .repair, .rename] {
            let key = model.markBusy(a, for: single)
            XCTAssertFalse(model.canStart(.eject, on: b))
            XCTAssertFalse(model.canStart(.format, on: b))
            XCTAssertFalse(model.canStartBatch(.eject))
            XCTAssertTrue(model.canStart(single, on: b))
            XCTAssertTrue(model.canStart(.eject, on: other))
            model.clearBusy(key)
        }
        for whole in [DeviceAction.eject, .format] {
            let key = model.markBusy(b, for: whole)
            for action in [DeviceAction.mount, .restore, .unmount, .repair, .rename, .format, .eject] {
                XCTAssertFalse(model.canStart(action, on: a))
                XCTAssertTrue(model.canStart(action, on: other))
            }
            model.notePhysicalRemoval(bsdName: a.parentDisk)
            XCTAssertTrue(model.isDeviceBusy(b), "消失回调不能提前解锁")
            if whole == .eject { model.finishEjection(on: key, succeeded: true) }
            model.clearBusy(key)
            model.devices = [a, b, other]
        }
        XCTAssertFalse(model.transitions.matches([b, other], after: .eject, device: a))
        XCTAssertTrue(model.transitions.matches([other], after: .eject, device: a))
    }

    func testTwoEntrypointsShareReservationAndCanRetryAfterFailedEject() async {
        let a = device("disk901s1"), sibling = device("disk901s2")
        let unmounted = device(a.disk, mounted: false)
        let model = makeModel([a, sibling])
        var readbacks = 0
        model.scanQueue.scanner = { [weak model] _ in
            readbacks += 1
            XCTAssertEqual(model?.busyDisks, [a.parentDisk])
            XCTAssertTrue(model?.scanQueue.occupied == true)
            return [unmounted, sibling]
        }
        model.perform(.eject, on: a, confirmed: true)
        // 不让出主线程，模拟另一入口在 SwiftUI 更新禁用状态前再次提交。
        model.perform(.eject, on: sibling)
        model.perform(.mount, on: a)
        model.runBatch(.eject, title: "Eject", symbol: "eject")
        XCTAssertEqual(model.deviceReservations.count, 1)
        XCTAssertFalse(model.canStart(.unmount, on: sibling))
        await waitForRelease(model)
        XCTAssertEqual(readbacks, 1)
        XCTAssertNotNil(model.alert)
        XCTAssertEqual(model.devices.first, unmounted)
        model.alert = nil
        XCTAssertTrue(model.canStart(.eject, on: unmounted))
        model.perform(.eject, on: unmounted)
        await waitForRelease(model)
        XCTAssertEqual(readbacks, 2)
    }

    func testBatchReservesAllTargetsAndEjectsOncePerParent() async {
        let a = device("disk901s1"), sibling = device("disk901s2"), other = device("disk902s1")
        let disks = [a, sibling, other]
        let model = makeModel(disks)
        var readbacks = [Set<String>]()
        model.scanQueue.scanner = { [weak model] _ in
            readbacks.append(model?.busyDisks ?? [])
            XCTAssertEqual(model?.deviceReservations.values.first, [a.parentDisk, other.parentDisk])
            return disks
        }
        model.runBatch(.eject, title: "Eject", symbol: "eject")
        model.runBatch(.unmount, title: "Unmount", symbol: "eject")
        model.perform(.mount, on: other)
        XCTAssertFalse(model.canStartBatch(.eject))
        XCTAssertFalse(model.canStart(.mount, on: other))
        XCTAssertEqual(model.deviceReservations.count, 1)
        await waitForRelease(model)
        XCTAssertEqual(readbacks, [[a.parentDisk], [other.parentDisk]])
    }

    func testBatchStopsUsingStaleTargetsAfterFailedReadback() async {
        let a = device("disk901s1"), b = device("disk902s1")
        let model = makeModel([a, b])
        var readbacks = [Set<String>]()
        model.scanQueue.scanner = { [weak model] _ in
            readbacks.append(model?.busyDisks ?? [])
            return nil
        }
        model.runBatch(.eject, title: "Eject", symbol: "eject")
        await waitForRelease(model)
        XCTAssertEqual(readbacks, [[a.parentDisk]], "回读失败时不得按旧盘号执行批量下一项")
        XCTAssertTrue(model.scanQueue.lastReadFailed)
        XCTAssertNotNil(model.alert)
        XCTAssertEqual(model.devices, [a, b])
    }

    func testInFlightScanRevalidatesSingleAndBatchBeforeRunning() async {
        for batch in [false, true] {
            let a = device("disk901s1"), b = device("disk902s1")
            var replacement = a
            replacement.volumeUuid = "new"
            let model = makeModel([a, b])
            var scans = 0
            model.scanQueue.scanner = { [weak model] _ in
                guard let model else { return [] }
                scans += 1
                guard scans == 1 else { XCTFail("旧确认不应触发命令回读"); return [] }
                if batch {
                    model.runBatch(.eject, title: "Eject", symbol: "eject")
                } else {
                    model.perform(.eject, on: a, confirmed: true)
                }
                await Task.yield()
                XCTAssertFalse(model.deviceReservations.isEmpty)
                XCTAssertTrue(model.busyDisks.isEmpty)
                return [replacement, b]
            }
            await model.refreshDevices(applyAutoMount: false)
            await waitForRelease(model)
            XCTAssertEqual(scans, 1)
            XCTAssertEqual(model.alert?.kind, batch ? .warning : nil)
            model.alert = nil
            model.perform(.eject, on: a)
            XCTAssertTrue(model.deviceReservations.isEmpty)
        }
    }

    func testMonitorAndManualRefreshCoalesceUntilActionReleases() async {
        let a = device("disk901s1", mounted: false)
        let model = makeModel([a])
        let scanned = expectation(description: "释放后只补扫一次")
        var scans = 0
        model.scanQueue.scanner = { [weak model] _ in
            XCTAssertTrue(model?.deviceReservations.isEmpty == true)
            scans += 1
            scanned.fulfill()
            return [a]
        }
        model.startDeviceAction(.eject, confirmed: false, targets: [a]) { _ in
            await model.refreshDevices()
            await model.refreshDevices(applyAutoMount: false, background: false)
            XCTAssertEqual(scans, 0)
        }
        await fulfillment(of: [scanned], timeout: 2)
        XCTAssertEqual(scans, 1)
        XCTAssertFalse(model.isScanningDevices)
        XCTAssertFalse(model.scanQueue.occupied)
    }

    func testConfirmEjectTakesPriorityOverDeferredAutoMountOfSiblings() async {
        let a = device("disk901s1"), b = device("disk901s2")
        let model = makeModel([a, b])
        var readbacks = [Set<String>]()
        model.scanQueue.scanner = { [weak model] _ in
            readbacks.append(model?.busyDisks ?? [])
            return [a, b]
        }
        model.windowConfirm = WindowConfirm(deviceAction: .eject, on: a, devices: model.devices) { [weak model] in
            model?.perform(.eject, on: a, confirmed: true)
        }
        await model.applyAutoMount(explicit: false)
        XCTAssertTrue(readbacks.isEmpty)
        XCTAssertTrue(model.autoMount.deferredForDialog)
        model.acceptWindowConfirm()
        await waitForRelease(model)
        XCTAssertNotNil(model.alert)
        model.alert = nil
        await model.applyAutoMount(explicit: false)
        XCTAssertEqual(readbacks, [[a.parentDisk]], "推出失败不能立即转读写或改挂同盘分区")
    }

    func testStartupRetriesFailedScanBeforeReportingAnEmptyList() async {
        let model = makeModel([])
        var scans = 0
        model.scanQueue.scanner = { [weak model] _ in
            scans += 1
            if scans == 1 { return nil }
            XCTAssertNil(model?.toast, "首扫失败时还不能报错")
            XCTAssertEqual(model?.deviceListAppearance, .scanning)
            XCTAssertTrue(model?.scanQueue.lastReadFailed == true)
            return []
        }
        await model.refreshDevicesAtStartup { }
        XCTAssertEqual(scans, 2)
        XCTAssertNil(model.toast)
        XCTAssertEqual(model.deviceListAppearance, .empty)
        XCTAssertFalse(model.scanQueue.lastReadFailed)
    }

    func testStartupReportsPersistentFailureOnlyAfterRecheck() async {
        let disk = device("disk901s1")
        let model = makeModel([disk])
        var scans = 0
        model.scanQueue.scanner = { [weak model] _ in
            scans += 1
            XCTAssertNil(model?.toast)
            throw scans == 1 ? DeviceScanner.Probe.mount : DeviceScanner.Probe.diskList
        }
        await model.refreshDevicesAtStartup { }
        XCTAssertEqual(scans, 2)
        XCTAssertEqual(model.toast?.text, L10n.t("messages.refreshFailed", ["error": "diskutil list"]))
        XCTAssertEqual(model.toast?.isError, true)
        XCTAssertTrue(model.didFinishDeviceScan)
        XCTAssertFalse(model.isScanningDevices)
        XCTAssertTrue(model.scanQueue.lastReadFailed)
        XCTAssertEqual(model.devices, [disk])
        XCTAssertNil(model.alert, "失败时不能对旧快照自动挂载")
    }

    func testStartupCoalescedRefreshDoesNotReportFailureAfterValidSnapshot() async {
        let model = makeModel([])
        var scans = 0
        model.scanQueue.scanner = { [weak model] _ in
            scans += 1
            if scans == 1 { return nil }
            if scans == 2 {
                await model?.refreshDevices()
                return []
            }
            return nil
        }
        await model.refreshDevicesAtStartup { }
        XCTAssertEqual(scans, 3)
        XCTAssertNil(model.toast)
        XCTAssertTrue(model.scanQueue.lastReadFailed)
        XCTAssertEqual(model.deviceListAppearance, .empty)
    }

    func testFailedRefreshKeepsLastSnapshotWithoutAutomaticActions() async {
        let disk = device("disk901s1")
        let model = makeModel([disk])
        var scans = 0
        model.scanQueue.scanner = { _ in scans += 1; return nil }
        await model.refreshDevices(background: false)
        XCTAssertEqual(scans, 1)
        XCTAssertEqual(model.devices, [disk])
        XCTAssertFalse(model.scanQueue.occupied)
        XCTAssertFalse(model.isScanningDevices)
        XCTAssertTrue(model.didFinishDeviceScan)
        XCTAssertNil(model.alert, "不能对上一次的快照自动挂载")
        XCTAssertEqual(model.toast?.isError, true)
        model.scanQueue.scanner = { _ in [] }
        await model.refreshDevices()
        XCTAssertTrue(model.devices.isEmpty, "下一次可信的空列表应正常发布")
        XCTAssertFalse(model.scanQueue.lastReadFailed)
    }

    func testQueuedActionRechecksTargetAfterScanFailure() async {
        let disk = device("disk901s1")
        var replacement = disk
        replacement.volumeUuid = "new"
        let model = makeModel([disk])
        var scans = 0
        model.scanQueue.scanner = { [weak model] _ in
            scans += 1
            if scans == 1 {
                model?.perform(.eject, on: disk)
                await Task.yield()
                return nil
            }
            XCTAssertTrue(model?.busyDisks.isEmpty == true)
            return [replacement]
        }
        await model.refreshDevices(applyAutoMount: false)
        await waitForRelease(model)
        XCTAssertEqual(scans, 2)
        XCTAssertNil(model.alert)
        XCTAssertEqual(model.devices, [replacement])
    }

    func testReinsertWithReusedDiskAndUUIDStartsOneNewAttempt() async {
        var old = device("disk901s1")
        old.isReadOnly = false
        old.mediaID = 11
        let other = device("disk902s1")
        let model = makeModel([old, other])
        model.rememberNTFSDevices(model.devices)
        for disk in model.devices {
            model.autoMount.recordManualAction(.mount, on: disk, devices: model.devices)
        }
        model.transitions.pin(old, for: .mount)

        // 拔出、重插之间没有空扫描，路径、卷 UUID、盘号也都没变。
        var reinserted = old
        reinserted.isReadOnly = true
        reinserted.mediaID = 22
        var attempts: [Set<String>] = []
        model.scanQueue.scanner = { [weak model] _ in
            if let busy = model?.busyDisks, !busy.isEmpty { attempts.append(busy) }
            return [reinserted, other]
        }
        await model.refreshDevices()
        XCTAssertEqual(model.devices.first, reinserted)
        XCTAssertNil(model.currentDevice(matching: old), "旧连接排队中的操作不能转交新连接")
        XCTAssertEqual(attempts, [[reinserted.devicePath]])
        model.alert = nil
        await model.refreshDevices()
        XCTAssertEqual(attempts, [[reinserted.devicePath]], "新连接失败后不能重复尝试，也不能影响另一块盘")
    }

    func testPhysicalRemovalClearsTemporaryCooldownButNotManualReadOnly() async {
        var old = device("disk901s1")
        old.isReadOnly = false
        let model = makeModel([old])
        // 还原只读后又手动转回读写，此时原来的 90 秒冷却尚未到期。
        model.autoMount.deferMounting(old)
        model.autoMount.recordManualAction(.mount, on: old, devices: [old])
        model.notePhysicalRemoval(bsdName: old.disk)
        model.notePhysicalRemoval(bsdName: old.parentDisk)
        let live = device(old.disk)
        let manual = device("disk901s2")
        AutoMount.markManualReadOnly(manual, settings: &model.settings)
        var attempts: [Set<String>] = []
        model.scanQueue.scanner = { [weak model] _ in
            if let busy = model?.busyDisks, !busy.isEmpty { attempts.append(busy) }
            return [live, manual]
        }
        await model.refreshDevices()
        XCTAssertEqual(attempts, [[live.devicePath]])
        XCTAssertTrue(AutoMount.isManuallyReadOnly(manual, settings: model.settings))
    }

    func testReadOnlySnapshotAloneDoesNotRestartAutoMount() async {
        var old = device("disk901s1")
        old.mediaID = 11
        old.isReadOnly = false
        let model = makeModel([old])
        model.autoMount.recordManualAction(.mount, on: old, devices: [old])
        var live = old
        live.isReadOnly = true
        model.scanQueue.scanner = { [weak model] _ in
            XCTAssertTrue(model?.busyDisks.isEmpty == true, "只读快照不是物理重插的证据")
            return [live]
        }
        await model.refreshDevices()
        live.mediaID = nil
        await model.refreshDevices()
        live.mediaID = old.mediaID
        await model.refreshDevices()
        XCTAssertNil(model.alert)
    }

    func testReinsertOnAnotherDiskNumberPreservesManualSibling() async {
        var old = device("disk901s1"), manual = device("disk901s2")
        old.mediaID = 11
        manual.mediaID = 11
        old.isReadOnly = false
        let model = makeModel([old, manual])
        model.autoMount.recordManualAction(.mount, on: old, devices: model.devices)
        AutoMount.markManualReadOnly(manual, settings: &model.settings)
        var live = device("disk903s1"), sibling = device("disk903s2")
        live.mediaID = 22
        sibling.mediaID = 22
        live.volumeUuid = old.volumeUuid
        sibling.volumeUuid = manual.volumeUuid
        var attempts: [Set<String>] = []
        model.scanQueue.scanner = { [weak model] _ in
            if let busy = model?.busyDisks, !busy.isEmpty { attempts.append(busy) }
            return [live, sibling]
        }
        await model.refreshDevices()
        model.alert = nil
        await model.refreshDevices()
        XCTAssertEqual(attempts, [[live.devicePath]])
        XCTAssertTrue(AutoMount.isManuallyReadOnly(sibling, settings: model.settings))
    }

    func testReinsertInvalidatesBatchEvenWhenVolumeDetailsMatch() throws {
        var old = device("disk901s1")
        old.mediaID = 11
        let batch = try XCTUnwrap(DeviceBatch(.eject, devices: [old]))
        var replacement = old
        replacement.mediaID = 22
        XCTAssertNil(batch.validatedTargets(in: [replacement]))
        XCTAssertFalse(DeviceTransitions().matches([replacement], after: .restore, device: old))
    }

    func testAutomaticMountSummarizesSiblingFailuresOnceAfterDialog() async {
        let a = device("disk901s1"), b = device("disk901s2")
        let model = makeModel([a, b])
        let summary = expectation(description: "两个卷都执行后再汇总")
        var results: [DeviceNotice.Result] = []
        let subscription = model.deviceResults.sink { result in
            results.append(result)
            summary.fulfill()
        }
        defer { subscription.cancel() }
        var readbacks = [Set<String>]()
        model.scanQueue.scanner = { [weak model] _ in
            readbacks.append(model?.busyDisks ?? [])
            return [a, b]
        }
        await model.applyAutoMount(explicit: false)
        XCTAssertNotNil(model.alert)
        XCTAssertTrue(results.isEmpty)
        XCTAssertTrue(model.islandBatches.isEmpty)
        model.alert = nil
        await fulfillment(of: [summary], timeout: 2)
        XCTAssertEqual(readbacks, [[a.devicePath], [b.devicePath]])
        let notice = DeviceNotice(batch: .mount, title: L10n.t("devices.mountAll"), targets: [a, b])
        XCTAssertEqual(results, [notice.summary(succeeded: 0, cancelled: 0)])
        XCTAssertTrue(results.first?.isError == true)
        XCTAssertTrue(model.islandBatches.isEmpty)
    }

    func testAutoMountResumesAfterDialogWithoutRepeatingFailedVolume() async {
        let a = device("disk901s1"), b = device("disk902s1")
        let model = makeModel([a, b])
        let resumed = expectation(description: "关闭第一卷的错误框后恢复第二卷")
        var readbacks = [Set<String>]()
        model.scanQueue.scanner = { [weak model] _ in
            guard let model else { return [] }
            readbacks.append(model.busyDisks)
            if readbacks.count == 2 { resumed.fulfill() }
            return [a, b]
        }
        await model.applyAutoMount(explicit: false)
        XCTAssertEqual(readbacks, [[a.devicePath]])
        XCTAssertNotNil(model.alert)
        model.alert = nil
        await fulfillment(of: [resumed], timeout: 2)
        XCTAssertEqual(readbacks, [[a.devicePath], [b.devicePath]])
        XCTAssertTrue(model.busyDisks.isEmpty)
        XCTAssertFalse(model.scanQueue.occupied)
    }
}
