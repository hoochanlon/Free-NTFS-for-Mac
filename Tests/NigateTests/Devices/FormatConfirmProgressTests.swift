import XCTest
@testable import Nigate

@MainActor
final class FormatConfirmProgressTests: XCTestCase {
    private func scanModel() -> AppModel {
        var settings = AppSettings(language: .zhCN)
        settings.preventSleep = false
        let model = AppModel(settings: settings, saveSettings: { _ in })
        model.dependencies = DependencyStatus(macfuse: true, ntfs3g: true, macosVersion: true, isProbed: true)
        model.beginDeviceScan()
        model.endDeviceScan(published: true)
        return model
    }

    func testOnlyVolumeKeepsFormattingThroughDisappearanceAndReadback() async {
        let language = L10n.language
        defer { L10n.apply(language) }
        let model = scanModel()
        let old = noticeDevice("disk901s1", name: "toshiba")
        let new = noticeDevice("disk901s2", name: "toshiba")
        model.devices = [old]
        model.rememberNTFSDevices([old])
        let key = model.markBusy(old, for: .format)
        let progress = model.deviceExecutionChanged(.format, on: old)
        progress(true)
        model.beginDeviceScan()
        model.notePhysicalRemoval(bsdName: old.disk)
        XCTAssertTrue(model.devices.isEmpty)
        XCTAssertTrue(model.deviceCards.isEmpty)
        XCTAssertTrue(model.isDeviceBusy(old))
        XCTAssertEqual(model.deviceListAppearance, .formatting)
        XCTAssertEqual(model.statusText, "正在格式化磁盘")
        XCTAssertTrue(model.progressHint?.contains("toshiba") == true)
        XCTAssertTrue(model.mergedDeviceScan([old]).isEmpty)
        XCTAssertTrue(model.mergedDeviceScan([new]).isEmpty)
        model.endDeviceScan(published: true)
        model.applyOptimisticDeviceState(.format, old)
        XCTAssertEqual(model.deviceListAppearance, .formatting)

        var scans = 0
        var finished = false
        await model.refreshDevicesAfterAction(.format, device: old, scan: { known in
            XCTAssertTrue(known.isEmpty)
            XCTAssertTrue(model.isScanningDevices)
            XCTAssertEqual(model.deviceListAppearance, .formatting)
            XCTAssertEqual(model.statusText, "正在格式化磁盘")
            XCTAssertFalse(finished)
            scans += 1
            return scans == 1 ? [] : [new]
        }) {
            XCTAssertEqual(model.devices, [new])
            XCTAssertFalse(model.isScanningDevices)
            progress(false)
            model.clearBusy(key)
            finished = true
        }
        XCTAssertTrue(finished)
        XCTAssertEqual(scans, 2)
        XCTAssertNil(model.progressHint)
        XCTAssertFalse(model.isDeviceBusy(new))
        XCTAssertEqual(model.deviceListAppearance, .cards)
        XCTAssertNotEqual(model.statusText, "正在格式化磁盘")
    }

    func testFormatDoesNotMaskOtherDisksOrRetainOldPartitions() {
        let language = L10n.language
        defer { L10n.apply(language) }
        let model = scanModel()
        let target = noticeDevice("disk901s1", name: "Data")
        let sibling = noticeDevice("disk901s2", name: "Backup")
        let other = noticeDevice("disk902s1", name: "Other")
        model.devices = [target, sibling, other]
        model.rememberNTFSDevices(model.devices)
        model.beginProgress(.format, for: [target])
        XCTAssertEqual(model.mergedDeviceScan(model.devices), [other])
        model.applyOptimisticDeviceState(.format, target)
        XCTAssertEqual(model.devices, [other])
        XCTAssertEqual(model.transitions.knownDevices, [other])
        XCTAssertEqual(model.deviceListAppearance, .cards)
        model.beginProgress(.format, for: [other])
        model.devices = model.mergedDeviceScan([target, other])
        XCTAssertEqual(model.deviceListAppearance, .formatting)
        XCTAssertEqual(model.mergedDeviceScan([target, other], readingBackFormat: target.parentDisk), [target])
        model.endProgress(.format, for: target)
        XCTAssertEqual(model.deviceListAppearance, .formatting)
        model.endProgress(.format, for: other)
        XCTAssertEqual(model.deviceListAppearance, .empty)
    }

    func testFormatReadbackWaitsForMountOnTargetDiskEvenIfPathIsReused() {
        let transitions = DeviceTransitions()
        let old = noticeDevice("disk901s2", name: "toshiba")
        var new = old
        new.partitionUuid = "new-partition"
        let other = noticeDevice("disk902s2", name: "toshiba")
        XCTAssertFalse(transitions.matches([other], after: .format, device: old))
        new.isUnmounted = true
        XCTAssertFalse(transitions.matches([new], after: .format, device: old))
        new.isUnmounted = false
        XCTAssertTrue(transitions.matches([new], after: .format, device: old))
        XCTAssertTrue(transitions.matches([], after: .eject, device: old))
    }

    func testFormatReadbackExhaustionLeavesNormalEmptyState() async {
        let language = L10n.language
        defer { L10n.apply(language) }
        let model = scanModel()
        let target = sampleFormatDevice()
        let progress = model.deviceExecutionChanged(.format, on: target)
        progress(true)
        var completions = 0
        await model.refreshDevicesAfterAction(.format, device: target, scan: { _ in
            XCTAssertEqual(model.deviceListAppearance, .formatting)
            return []
        }) {
            completions += 1
            progress(false)
        }
        XCTAssertEqual(completions, 1)
        XCTAssertFalse(model.isScanningDevices)
        XCTAssertEqual(model.deviceListAppearance, .empty)
        XCTAssertEqual(model.statusText, L10n.t("status.waitingDevices"))
        XCTAssertTrue(model.operationRing.actions.isEmpty)
    }

    func testFormatWaitAndFailureDoNotLeaveStaleStatus() {
        let language = L10n.language
        defer { L10n.apply(language) }
        let model = scanModel()
        model.settings.dynamicIslandHints = false
        let target = sampleFormatDevice()
        let key = model.markBusy(target, for: .format)
        let progress = model.deviceExecutionChanged(.format, on: target)
        model.beginDeviceScan()
        model.updateStatus()
        XCTAssertEqual(model.deviceListAppearance, .scanning)
        progress(true)
        XCTAssertEqual(model.deviceListAppearance, .formatting)
        XCTAssertEqual(model.statusText, "正在格式化磁盘")
        progress(false)
        XCTAssertEqual(model.deviceListAppearance, .scanning)
        XCTAssertEqual(model.statusText, L10n.t("status.scanningDevices"))
        progress(true)
        model.endDeviceScan(published: true)
        progress(false)
        model.clearBusy(key)
        XCTAssertEqual(model.deviceListAppearance, .empty)
        XCTAssertEqual(model.statusText, L10n.t("status.waitingDevices"))
    }

    func testCancellingFormatConfirmationNeverStartsProgress() {
        let model = AppModel()
        var ran = false
        model.windowConfirm = WindowConfirm(
            title: "format",
            message: "",
            symbol: "internaldrive",
            critical: true,
            confirmTitle: "erase",
            action: { ran = true }
        )
        XCTAssertNil(model.bottomProgress.publishedKind)
        XCTAssertNil(model.progressHint)
        model.cancelWindowConfirm()
        XCTAssertNil(model.windowConfirm)
        XCTAssertNil(model.bottomProgress.publishedKind)
        XCTAssertNil(model.progressHint)
        XCTAssertFalse(ran)
    }

    func testAcceptedFormatWaitsForExecutionAndSurvivesSheetDismissal() {
        let model = AppModel()
        let device = sampleFormatDevice()
        var execution: (@MainActor (Bool) -> Void)?
        model.windowConfirm = WindowConfirm(
            title: "format",
            message: "",
            symbol: "internaldrive",
            critical: true,
            confirmTitle: "erase",
            action: { execution = model.executionProgress(.format, on: device) }
        )
        model.acceptWindowConfirm()
        XCTAssertNotNil(execution)
        XCTAssertNil(model.windowConfirm)
        XCTAssertNil(model.progressHint)
        XCTAssertNil(model.bottomProgress.publishedKind)

        execution?(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .format(names: ["toshiba 32"]))
        XCTAssertNotNil(model.progressHint)
        model.dismissWindowConfirm()
        XCTAssertEqual(model.bottomProgress.publishedKind, .format(names: ["toshiba 32"]))
        execution?(false)
        XCTAssertNil(model.progressHint)
    }

    func testCancelledRestoreBeforeExecutionDoesNotClearAnotherRestore() {
        let model = AppModel()
        let device = sampleFormatDevice()
        let running = model.executionProgress(.restore, on: device)
        let waiting = model.executionProgress(.restore, on: device)
        XCTAssertNil(model.progressHint)
        waiting(false)
        XCTAssertNil(model.progressHint)
        running(true)
        let cancelled = model.executionProgress(.restore, on: device)
        cancelled(false)
        XCTAssertEqual(model.bottomProgress.publishedKind, .restoreReadOnly(names: [device.volumeName]))
        running(false)
        XCTAssertNil(model.progressHint)
    }

    func testBatchOnlyAggregatesDuringExecutionAndPausesForNextInput() {
        let model = AppModel()
        let first = sampleFormatDevice()
        let second = sampleOtherDevice()
        let batch = model.executionProgress(.restore, on: first, remaining: [second])
        XCTAssertNil(model.progressHint)
        batch(true)
        batch(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .restoreReadOnly(names: [first.volumeName, second.volumeName]))
        batch(false)
        let next = model.executionProgress(.restore, on: second)
        XCTAssertNil(model.progressHint)
        next(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .restoreReadOnly(names: [second.volumeName]))
        next(false)
        XCTAssertNil(model.progressHint)
    }

    func testReauthorizationAndCancellationLeaveConcurrentEjectVisible() {
        let model = AppModel()
        let eject = model.executionProgress(.eject, on: sampleOtherDevice())
        eject(true)
        let device = sampleFormatDevice()
        let format = model.executionProgress(.format, on: device)
        XCTAssertEqual(model.bottomProgress.publishedKind, .eject(names: ["Other"]))
        format(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .format(names: [device.volumeName]))
        format(false)
        XCTAssertEqual(model.bottomProgress.publishedKind, .eject(names: ["Other"]))
        format(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .format(names: [device.volumeName]))
        format(false)
        format(false)
        XCTAssertEqual(model.bottomProgress.publishedKind, .eject(names: ["Other"]))
        eject(false)
        XCTAssertNil(model.progressHint)
    }

    func testOverlappingAutoAndManualMountKeepSharedVolumeUntilBothFinish() {
        let model = AppModel()
        var first = sampleFormatDevice()
        var second = sampleOtherDevice()
        first.isReadOnly = true
        second.isReadOnly = true
        let auto = model.executionProgress(.mount, on: first, remaining: [second])
        let manual = model.executionProgress(.mount, on: second)
        XCTAssertNil(model.progressHint)
        auto(true)
        manual(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .remountReadWrite(names: [first.volumeName, second.volumeName]))
        auto(false)
        XCTAssertEqual(model.bottomProgress.publishedKind, .remountReadWrite(names: [second.volumeName]))
        manual(false)
        XCTAssertNil(model.progressHint)
    }

    private func sampleOtherDevice() -> NTFSDevice {
        NTFSDevice(
            disk: "disk6s2", devicePath: "/dev/disk6s2", volume: "/Volumes/Other",
            volumeName: "Other", volumeUuid: nil, isReadOnly: false, options: "local",
            isMounted: true, isUnmounted: false, canFormat: true, capacity: nil
        )
    }

    private func sampleFormatDevice() -> NTFSDevice {
        NTFSDevice(
            disk: "disk5s2",
            devicePath: "/dev/disk5s2",
            volume: "/Volumes/toshiba 32",
            volumeName: "toshiba 32",
            volumeUuid: nil,
            isReadOnly: false,
            options: "local",
            isMounted: true,
            isUnmounted: false,
            canFormat: true,
            capacity: nil
        )
    }
}
