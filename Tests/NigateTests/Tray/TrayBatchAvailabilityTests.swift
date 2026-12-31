import SwiftUI
import XCTest
@testable import Nigate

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
