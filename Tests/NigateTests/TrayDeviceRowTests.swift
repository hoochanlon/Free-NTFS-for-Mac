import XCTest
@testable import Nigate

final class TrayDeviceRowTests: XCTestCase {
    func testUnmountedRowWithoutCapacityKeepsNameAndStatus() {
        let device = sample(mounted: false, capacity: nil)
        XCTAssertNil(TrayDeviceRow.capacityLine(device))
        XCTAssertEqual(TrayDeviceRow.accessibilityLabel(device, status: "已卸载"), "新加卷, 已卸载")
    }

    func testMountedRowWithoutCapacityKeepsNameAndStatus() {
        let device = sample(mounted: true, capacity: nil)
        XCTAssertNil(TrayDeviceRow.capacityLine(device))
        XCTAssertEqual(TrayDeviceRow.accessibilityLabel(device, status: "可读写"), "新加卷, 可读写")
    }

    func testCapacityLineMatchesMainInterface() {
        let previous = L10n.language
        L10n.apply(.zhCN)
        defer { L10n.apply(previous) }

        let capacity = cap(total: 32_011_000_000, used: 8_581_000_000, available: 23_430_000_000)
        let mounted = sample(mounted: true, capacity: capacity)
        let unmounted = sample(mounted: false, capacity: capacity)

        XCTAssertEqual(TrayDeviceRow.capacityLine(mounted), CapacityText.summary(capacity))
        XCTAssertEqual(TrayDeviceRow.capacityLine(unmounted), CapacityText.summary(capacity))
        XCTAssertTrue(CapacityText.summary(capacity).contains(L10n.t("devices.available")))
        XCTAssertTrue(CapacityText.summary(capacity).contains(L10n.t("devices.total")))
        XCTAssertTrue(CapacityText.summary(capacity).contains(L10n.t("devices.usageRate")))
        XCTAssertTrue(CapacityText.summary(capacity).contains(capacity.usedPercentLabel))
    }
}

final class TrayPanelPlacementTests: XCTestCase {
    private let visible = CGRect(x: 0, y: 0, width: 1440, height: 878)
    private let size = CGSize(width: TrayLayout.width, height: 320)

    func testEstimatedHeightGrowsWithDevices() {
        let one = TrayLayout.estimatedHeight(deviceCount: 1, hasHint: false)
        let two = TrayLayout.estimatedHeight(deviceCount: 2, hasHint: false)
        XCTAssertEqual(two - one, TrayLayout.cardHeight + TrayLayout.cardGap, accuracy: 0.5)
        XCTAssertEqual(two, TrayLayout.estimatedHeight(deviceCount: 4, hasHint: false), accuracy: 0.5)
        XCTAssertEqual(
            TrayLayout.estimatedHeight(deviceCount: 4, hasHint: false),
            TrayLayout.estimatedHeight(deviceCount: 6, hasHint: false),
            accuracy: 0.5
        )
        XCTAssertEqual(
            TrayLayout.estimatedHeight(deviceCount: 1, hasHint: true) - one,
            30,
            accuracy: 0.5
        )
    }

    func testEstimatedHeightUsesPreferredListHeight() {
        let list = TrayLayout.maxListHeight
        let two = TrayLayout.estimatedHeight(deviceCount: 4, hasHint: false)
        let stretched = TrayLayout.estimatedHeight(deviceCount: 4, hasHint: false, listHeight: list)
        XCTAssertEqual(stretched - two, list - TrayLayout.defaultListHeight, accuracy: 0.5)
    }

    func testFourOrMoreDevicesScrollInsteadOfGrowing() {
        XCTAssertFalse(TrayLayout.needsScroll(1))
        XCTAssertFalse(TrayLayout.needsScroll(2))
        XCTAssertTrue(TrayLayout.needsScroll(3))
        XCTAssertTrue(TrayLayout.needsScroll(4))
        XCTAssertEqual(TrayLayout.listHeight(deviceCount: 4), TrayLayout.defaultListHeight, accuracy: 0.5)
        XCTAssertEqual(TrayLayout.listHeight(deviceCount: 2), TrayLayout.defaultListHeight, accuracy: 0.5)
        XCTAssertLessThan(TrayLayout.listHeight(deviceCount: 1), TrayLayout.defaultListHeight)
    }

    func testBottomDragCapsAtFourCards() {
        let two = TrayListResize.minListHeight(deviceCount: 6)
        let four = TrayListResize.maxListHeight(deviceCount: 6)
        XCTAssertEqual(two, TrayLayout.defaultListHeight, accuracy: 0.5)
        XCTAssertEqual(four, TrayLayout.maxListHeight, accuracy: 0.5)
        XCTAssertEqual(four - two, 2 * (TrayLayout.cardHeight + TrayLayout.cardGap), accuracy: 0.5)
        XCTAssertEqual(TrayListResize.clamp(0, deviceCount: 6), two, accuracy: 0.5)
        XCTAssertEqual(TrayListResize.clamp(10_000, deviceCount: 6), four, accuracy: 0.5)
        XCTAssertFalse(TrayListResize.canResize(deviceCount: 0))
        XCTAssertFalse(TrayListResize.canResize(deviceCount: 1))
        XCTAssertFalse(TrayListResize.canResize(deviceCount: 2))
        XCTAssertTrue(TrayListResize.canResize(deviceCount: 3))
        XCTAssertTrue(TrayListResize.canResize(deviceCount: 4))
        XCTAssertEqual(
            TrayListResize.maxListHeight(deviceCount: 3),
            TrayLayout.listHeight(deviceCount: 3, limit: 4),
            accuracy: 0.5
        )
        XCTAssertLessThan(TrayListResize.maxListHeight(deviceCount: 3), four)
    }

    func testMaxStretchStopsAtMeasuredCards() {
        let measured: CGFloat = 400
        XCTAssertEqual(
            TrayListResize.maxListHeight(deviceCount: 4, contentHeight: measured),
            measured,
            accuracy: 0.5
        )
        XCTAssertEqual(
            TrayListResize.clamp(10_000, deviceCount: 4, contentHeight: measured),
            measured,
            accuracy: 0.5
        )
        let card = (measured - 3 * TrayLayout.cardGap) / 4
        XCTAssertEqual(
            TrayListResize.minListHeight(deviceCount: 4, contentHeight: measured),
            2 * card + TrayLayout.cardGap,
            accuracy: 0.5
        )
        XCTAssertLessThan(
            TrayListResize.maxListHeight(deviceCount: 6, contentHeight: 600),
            600
        )
    }

    func testRestoredListHeightKeepsPreferredStretch() {
        let preferred = TrayLayout.maxListHeight
        XCTAssertEqual(
            TrayListResize.restoredListHeight(preferred: preferred, deviceCount: 6),
            preferred,
            accuracy: 0.5
        )
        XCTAssertEqual(
            TrayListResize.restoredListHeight(preferred: nil, deviceCount: 6),
            TrayLayout.defaultListHeight,
            accuracy: 0.5
        )
        XCTAssertEqual(
            TrayListResize.restoredListHeight(preferred: preferred, deviceCount: 3),
            TrayListResize.maxListHeight(deviceCount: 3),
            accuracy: 0.5
        )
        XCTAssertEqual(
            TrayListResize.restoredListHeight(preferred: preferred, deviceCount: 1),
            TrayListResize.minListHeight(deviceCount: 1),
            accuracy: 0.5
        )
    }

    func testTrayListHeightSettingRoundTrip() throws {
        var settings = AppSettings()
        settings.trayListHeight = Double(TrayLayout.maxListHeight)
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.trayListHeight, Double(TrayLayout.maxListHeight))
        let fresh = try JSONDecoder().decode(AppSettings.self, from: try JSONEncoder().encode(AppSettings()))
        XCTAssertNil(fresh.trayListHeight)
    }

    func testCentersUnderStatusItemWhenItFits() {
        let button = CGRect(x: 700, y: 878, width: 22, height: 22)
        let origin = TrayPanelPlacement.origin(button: button, size: size, visible: visible)
        XCTAssertEqual(origin.x + size.width / 2, button.midX, accuracy: 0.5)
        XCTAssertEqual(origin.y + size.height, button.minY - TrayPanelPlacement.gap, accuracy: 0.5)
    }

    func testTopEdgeStaysGluedWhenHeightChanges() {
        let button = CGRect(x: 700, y: 878, width: 22, height: 22)
        let short = TrayPanelPlacement.origin(
            button: button,
            size: CGSize(width: TrayLayout.width, height: 200),
            visible: visible
        )
        let tall = TrayPanelPlacement.origin(
            button: button,
            size: CGSize(width: TrayLayout.width, height: 500),
            visible: visible
        )
        let expectedTop = button.minY - TrayPanelPlacement.gap
        XCTAssertEqual(short.y + 200, expectedTop, accuracy: 0.5)
        XCTAssertEqual(tall.y + 500, expectedTop, accuracy: 0.5)
    }

    func testAttachesToVisibleTopWhenButtonSitsInsideMenuBar() {
        let button = CGRect(x: 700, y: 880, width: 22, height: 22)
        let origin = TrayPanelPlacement.origin(button: button, size: size, visible: visible)
        XCTAssertEqual(origin.y + size.height, visible.maxY - TrayPanelPlacement.gap, accuracy: 0.5)
    }

    func testNearRightEdgeIsClamped() {
        let button = CGRect(x: 1420, y: 878, width: 22, height: 22)
        let origin = TrayPanelPlacement.origin(button: button, size: size, visible: visible)
        XCTAssertLessThan(origin.x + size.width / 2, button.midX)
        XCTAssertGreaterThanOrEqual(origin.x, visible.minX + TrayPanelPlacement.screenPad)
        XCTAssertLessThanOrEqual(origin.x + size.width, visible.maxX - TrayPanelPlacement.screenPad)
    }

    func testNearLeftEdgeIsClamped() {
        let button = CGRect(x: 8, y: 878, width: 22, height: 22)
        let origin = TrayPanelPlacement.origin(button: button, size: size, visible: visible)
        XCTAssertGreaterThan(origin.x + size.width / 2, button.midX)
        XCTAssertGreaterThanOrEqual(origin.x, visible.minX + TrayPanelPlacement.screenPad)
    }

    func testTallPanelDoesNotGoBelowVisibleArea() {
        let button = CGRect(x: 200, y: 200, width: 22, height: 22)
        let tall = CGSize(width: TrayLayout.width, height: 500)
        let origin = TrayPanelPlacement.origin(button: button, size: tall, visible: visible)
        XCTAssertGreaterThanOrEqual(origin.y, visible.minY + TrayPanelPlacement.screenPad)
    }
}

final class TrayBatchAvailabilityTests: XCTestCase {
    func testBatchConfirmationOnlyIncludesAffectedVolumes() {
        var writable = sample(mounted: true, readOnly: false)
        writable.disk = "disk5s1"
        writable.devicePath = "/dev/disk5s1"
        let readOnly = sample(mounted: true, readOnly: true)
        var offline = sample(mounted: false, readOnly: true)
        offline.disk = "disk6s1"
        offline.devicePath = "/dev/disk6s1"
        let volumes = [writable, readOnly, offline]
        XCTAssertEqual(DeviceBatch(.mount, devices: volumes)?.targets, [readOnly, offline])
        XCTAssertEqual(DeviceBatch(.restore, devices: volumes)?.targets, [writable])
        XCTAssertEqual(DeviceBatch(.unmount, devices: volumes)?.targets, [writable, readOnly])
        XCTAssertEqual(DeviceBatch(.eject, devices: volumes)?.targets, volumes)
        XCTAssertNil(DeviceBatch(.restore, devices: [readOnly, offline]))
        XCTAssertNil(DeviceBatch(.eject, devices: []))
        XCTAssertNil(DeviceBatch(.format, devices: volumes))
    }

    func testBatchConfirmationCountsOnlyAffectedDisks() throws {
        var first = sample(mounted: true, readOnly: false)
        first.disk = "disk4s1"
        first.devicePath = "/dev/disk4s1"
        var sibling = first
        sibling.disk = "disk4s2"
        sibling.devicePath = "/dev/disk4s2"
        var other = sample(mounted: true, readOnly: true)
        other.disk = "disk5s1"
        other.devicePath = "/dev/disk5s1"

        let single = try XCTUnwrap(DeviceBatch(.eject, devices: [first]))
        XCTAssertFalse(single.requiresConfirmation(enabled: true))
        let sameDisk = try XCTUnwrap(DeviceBatch(.unmount, devices: [first, sibling]))
        XCTAssertFalse(sameDisk.requiresConfirmation(enabled: true))

        let devices = [first, sibling, other]
        let restore = try XCTUnwrap(DeviceBatch(.restore, devices: devices))
        XCTAssertFalse(restore.requiresConfirmation(enabled: true))
        let mount = try XCTUnwrap(DeviceBatch(.mount, devices: devices))
        XCTAssertFalse(mount.requiresConfirmation(enabled: true))
        for action in [DeviceAction.unmount, .eject] {
            let batch = try XCTUnwrap(DeviceBatch(action, devices: devices))
            XCTAssertTrue(batch.requiresConfirmation(enabled: true))
            XCTAssertFalse(batch.requiresConfirmation(enabled: false))
        }
    }

    func testBatchRejectsChangedTargetsButAllowsReorderedScans() throws {
        var first = sample(mounted: true, readOnly: false)
        first.volumeUuid = "original"
        var second = sample(mounted: true, readOnly: true)
        second.disk = "disk5s1"
        second.devicePath = "/dev/disk5s1"
        let batch = try XCTUnwrap(DeviceBatch(.eject, devices: [first, second]))
        XCTAssertNotNil(batch.validatedTargets(in: [second, first]))
        XCTAssertNil(batch.validatedTargets(in: [first]))
        let single = try XCTUnwrap(DeviceBatch(.eject, devices: [first]))
        XCTAssertNil(single.validatedTargets(in: [first, second]))
        first.isReadOnly = true
        XCTAssertNil(batch.validatedTargets(in: [first, second]))
        first.isReadOnly = false
        first.volumeUuid = "replacement"
        XCTAssertNil(batch.validatedTargets(in: [first, second]))
    }

    @MainActor
    func testBatchPromptsAreLocalized() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            for action in [DeviceAction.mount, .restore, .unmount, .eject] {
                let key = "devices.batchConfirm.\(action.rawValue)"
                let message = L10n.t(key, ["count": "23"])
                XCTAssertTrue(message.contains("23"), "\(language): \(key)")
                XCTAssertFalse(message.contains("{count}"))
            }
            let changed = "devices.batchConfirm.changed"
            XCTAssertNotEqual(L10n.t(changed), changed, language.rawValue)
        }
    }

    func testMountUnmountedOnlyWhenNeedsMount() {
        XCTAssertTrue(TrayBatchAvailability.canMountUnmounted([sample(mounted: false, readOnly: true)]))
        XCTAssertFalse(TrayBatchAvailability.canMountUnmounted([sample(mounted: true, readOnly: true)]))
        XCTAssertFalse(TrayBatchAvailability.canMountUnmounted([]))
    }

    func testMountReadOnlyOnlyWhenMountedReadOnly() {
        XCTAssertTrue(TrayBatchAvailability.canMountReadOnly([sample(mounted: true, readOnly: true)]))
        XCTAssertFalse(TrayBatchAvailability.canMountReadOnly([sample(mounted: true, readOnly: false)]))
        XCTAssertFalse(TrayBatchAvailability.canMountReadOnly([sample(mounted: false, readOnly: true)]))
    }

    func testRestoreOnlyWhenReadWrite() {
        XCTAssertTrue(TrayBatchAvailability.canRestore([sample(mounted: true, readOnly: false)]))
        XCTAssertFalse(TrayBatchAvailability.canRestore([sample(mounted: true, readOnly: true)]))
        XCTAssertFalse(TrayBatchAvailability.canRestore([sample(mounted: false, readOnly: true)]))
    }

    func testUnmountWhenMounted() {
        XCTAssertTrue(TrayBatchAvailability.canUnmount([sample(mounted: true, readOnly: true)]))
        XCTAssertFalse(TrayBatchAvailability.canUnmount([sample(mounted: false, readOnly: true)]))
    }

    func testEjectWhenListIsNotEmpty() {
        XCTAssertTrue(TrayBatchAvailability.canEject([sample(mounted: false, readOnly: true)]))
        XCTAssertFalse(TrayBatchAvailability.canEject([]))
    }

    private func sample(mounted: Bool, readOnly: Bool) -> NTFSDevice {
        NTFSDevice(
            disk: "disk4s1",
            devicePath: "/dev/disk4s1",
            volume: mounted ? "/Volumes/新加卷" : "",
            volumeName: "新加卷",
            volumeUuid: nil,
            isReadOnly: readOnly,
            options: "",
            isMounted: mounted,
            isUnmounted: !mounted,
            canFormat: false,
            capacity: nil
        )
    }
}

private func sample(mounted: Bool, capacity: Capacity?) -> NTFSDevice {
    NTFSDevice(
        disk: "disk4s1",
        devicePath: "/dev/disk4s1",
        volume: mounted ? "/Volumes/新加卷" : "",
        volumeName: "新加卷",
        volumeUuid: nil,
        isReadOnly: !mounted,
        options: "",
        isMounted: mounted,
        isUnmounted: !mounted,
        canFormat: false,
        capacity: capacity
    )
}

private func cap(
    total: Int64 = 32_011_000_000,
    used: Int64 = 8_581_000_000,
    available: Int64 = 23_430_000_000
) -> Capacity {
    Capacity(total: total, used: used, available: available)
}

final class TrayPanelDismissalTests: XCTestCase {
    private let panel = CGRect(x: 100, y: 100, width: 420, height: 500)
    private let statusItem = CGRect(x: 500, y: 800, width: 24, height: 24)

    func testPanelClickDoesNotDismiss() {
        XCTAssertFalse(TrayPanelDismissal.shouldDismiss(
            at: CGPoint(x: 300, y: 300),
            panelFrame: panel,
            statusItemFrame: statusItem
        ))
    }

    func testStatusItemClickIsLeftForToggleAction() {
        XCTAssertFalse(TrayPanelDismissal.shouldDismiss(
            at: CGPoint(x: 512, y: 812),
            panelFrame: panel,
            statusItemFrame: statusItem
        ))
        XCTAssertFalse(TrayPanelDismissal.shouldDismiss(
            at: CGPoint(x: 498, y: 812),
            panelFrame: panel,
            statusItemFrame: statusItem
        ))
    }

    func testStatusItemTakesPrecedenceWhenFramesOverlap() {
        let panelOverlappingStatusItem = CGRect(x: 100, y: 100, width: 420, height: 730)
        XCTAssertFalse(TrayPanelDismissal.shouldDismiss(
            at: CGPoint(x: 512, y: 812),
            panelFrame: panelOverlappingStatusItem,
            statusItemFrame: statusItem
        ))
    }

    func testOtherOutsideClickDismisses() {
        XCTAssertTrue(TrayPanelDismissal.shouldDismiss(
            at: CGPoint(x: 700, y: 500),
            panelFrame: panel,
            statusItemFrame: statusItem
        ))
    }

    func testOutsideClickDismissesWhenStatusItemIsUnavailable() {
        XCTAssertTrue(TrayPanelDismissal.shouldDismiss(
            at: CGPoint(x: 700, y: 500),
            panelFrame: panel,
            statusItemFrame: nil
        ))
    }
}
