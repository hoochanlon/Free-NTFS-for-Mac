import XCTest
@testable import Nigate

final class AutoMountTests: XCTestCase {
    func testMountedReadOnlyVolumeIsAlwaysACandidate() {
        let device = NTFSDevice(
            disk: "disk4s2",
            devicePath: "/dev/disk4s2",
            volume: "/Volumes/Backup",
            volumeName: "Backup",
            volumeUuid: "uuid-4",
            isReadOnly: true,
            options: "read-only",
            isMounted: true,
            isUnmounted: false,
            canFormat: true,
            capacity: nil
        )

        XCTAssertEqual(AutoMount.candidates(
            devices: [device],
            settings: AppSettings(),
            attempted: [],
            cooldown: [:],
            inProgress: [],
            explicit: false
        ).map(\.identity), [device.identity])
    }

    func testManualReadOnlyPreferenceBlocksAutoMount() {
        let device = NTFSDevice(
            disk: "disk4s2",
            devicePath: "/dev/disk4s2",
            volume: "/Volumes/Backup",
            volumeName: "Backup",
            volumeUuid: "uuid-4",
            isReadOnly: true,
            options: "read-only",
            isMounted: true,
            isUnmounted: false,
            canFormat: true,
            capacity: nil
        )
        var settings = AppSettings()
        settings.manuallyReadOnlyDevices = [device.identity]

        XCTAssertTrue(AutoMount.candidates(
            devices: [device],
            settings: settings,
            attempted: [],
            cooldown: [:],
            inProgress: [],
            explicit: true
        ).isEmpty)
    }

    func testMarkManualReadOnlyTracksDiskAndUUID() {
        let device = NTFSDevice(
            disk: "disk4s1",
            devicePath: "/dev/disk4s1",
            volume: "/Volumes/Samsung USB",
            volumeName: "Samsung USB",
            volumeUuid: "B280EF1C-95EF-4CC4-BCCE-A152DBA1528A",
            isReadOnly: true,
            options: "read-only",
            isMounted: true,
            isUnmounted: false,
            canFormat: true,
            capacity: nil
        )
        var settings = AppSettings()
        AutoMount.markManualReadOnly(device, settings: &settings)

        // uuid 缺失时仍能靠 disk 挡住
        let withoutUUID = NTFSDevice(
            disk: device.disk,
            devicePath: device.devicePath,
            volume: device.volume,
            volumeName: device.volumeName,
            volumeUuid: nil,
            isReadOnly: true,
            options: "read-only",
            isMounted: true,
            isUnmounted: false,
            canFormat: true,
            capacity: nil
        )
        XCTAssertTrue(AutoMount.isManuallyReadOnly(withoutUUID, settings: settings))
        XCTAssertTrue(AutoMount.candidates(
            devices: [withoutUUID],
            settings: settings,
            attempted: [],
            cooldown: [:],
            inProgress: [],
            explicit: true
        ).isEmpty)

        AutoMount.clearManualReadOnly(device, settings: &settings)
        XCTAssertFalse(AutoMount.isManuallyReadOnly(device, settings: settings))
    }

    func testDuplicateMountRowsCollapseToOneTarget() {
        let first = readOnlyDevice(disk: "disk5s1", name: "Samsung USB", uuid: nil)
        var second = readOnlyDevice(disk: "disk5s1", name: "Samsung USB", uuid: "vol-samsung")
        second.volumeUuid = "vol-samsung"
        let sandisk = readOnlyDevice(disk: "disk4s2", name: "SanDisk 32G", uuid: "vol-sandisk")
        var sandiskRW = sandisk
        sandiskRW.isReadOnly = false

        let targets = AutoMount.targets(
            devices: [sandiskRW, first, second],
            settings: AppSettings(),
            attempted: [],
            cooldown: [:],
            inProgress: [],
            explicit: false
        )
        XCTAssertEqual(targets.map(\.disk), ["disk5s1"])
    }

    func testSiblingDiskIdStaysBlockedAfterTheVolumeIsClaimed() {
        let mounted = readOnlyDevice(disk: "disk5s1", name: "Samsung USB", uuid: "vol-samsung")
        var alias = readOnlyDevice(disk: "disk6s1", name: "Samsung USB", uuid: "vol-samsung")
        alias.volume = "/Volumes/Samsung USB 1"
        alias.volumeUuid = "vol-samsung"
        let attempted = Set(AutoMount.recordKeys(mounted))

        XCTAssertTrue(alias.sameMount(as: mounted))
        XCTAssertTrue(AutoMount.candidates(
            devices: [alias],
            settings: AppSettings(),
            attempted: attempted,
            cooldown: [:],
            inProgress: [],
            explicit: false
        ).isEmpty)
    }

    func testDistinctVolumesBothStayCandidates() {
        let samsung = readOnlyDevice(disk: "disk5s1", name: "Samsung USB", uuid: "vol-samsung")
        let sandisk = readOnlyDevice(disk: "disk4s2", name: "SanDisk 32G", uuid: "vol-sandisk")
        let targets = AutoMount.targets(
            devices: [sandisk, samsung],
            settings: AppSettings(),
            attempted: [],
            cooldown: [:],
            inProgress: [],
            explicit: false
        )
        XCTAssertEqual(Set(targets.map(\.volumeName)), ["Samsung USB", "SanDisk 32G"])
    }

    func testSameLabelDifferentPartitionsBothStayCandidates() {
        let first = readOnlyDevice(disk: "disk8s1", name: "新加卷", uuid: "vol-a")
        let second = readOnlyDevice(disk: "disk8s2", name: "新加卷", uuid: "vol-b")
        let attempted = Set(AutoMount.recordKeys(first))
        XCTAssertFalse(AutoMount.isRecorded(second, in: attempted))
        let targets = AutoMount.targets(
            devices: [first, second],
            settings: AppSettings(),
            attempted: attempted,
            cooldown: [:],
            inProgress: [],
            explicit: false
        )
        XCTAssertEqual(Set(targets.map(\.disk)), ["disk8s2"])
        XCTAssertEqual(
            Set(AutoMount.targets(
                devices: [first, second],
                settings: AppSettings(),
                attempted: [],
                cooldown: [:],
                inProgress: [],
                explicit: false
            ).map(\.disk)),
            ["disk8s1", "disk8s2"]
        )
    }

    func testEmptyVolumeUUIDDoesNotAliasDistinctPartitions() {
        let first = readOnlyDevice(disk: "disk8s1", name: "新加卷", uuid: "")
        let second = readOnlyDevice(disk: "disk8s2", name: "新加卷", uuid: "")
        XCTAssertEqual(first.identity, "disk8s1")
        XCTAssertEqual(second.identity, "disk8s2")
        XCTAssertFalse(first.sameMount(as: second))
        XCTAssertFalse(AutoMount.isRecorded(second, in: Set(AutoMount.recordKeys(first))))
        XCTAssertEqual(
            Set(AutoMount.targets(
                devices: [first, second],
                settings: AppSettings(),
                attempted: [],
                cooldown: [:],
                inProgress: [],
                explicit: false
            ).map(\.disk)),
            ["disk8s1", "disk8s2"]
        )
    }

    func testMBRSameLabelPartitionsBothStayCandidates() {
        let first = readOnlyDevice(disk: "disk8s1", name: "新加卷", uuid: nil)
        var second = readOnlyDevice(disk: "disk8s2", name: "新加卷", uuid: nil)
        second.volume = "/Volumes/新加卷 1"
        XCTAssertEqual(first.identity, "disk8s1")
        XCTAssertFalse(AutoMount.isRecorded(second, in: Set(AutoMount.recordKeys(first))))
        XCTAssertEqual(
            Set(AutoMount.targets(
                devices: [first, second],
                settings: AppSettings(),
                attempted: [],
                cooldown: [:],
                inProgress: [],
                explicit: false
            ).map(\.disk)),
            ["disk8s1", "disk8s2"]
        )
    }

    func testPruningStaleDropsUnpluggedVolumeButKeepsLiveFailure() {
        let first = readOnlyDevice(disk: "disk8s1", name: "新加卷", uuid: nil)
        let second = readOnlyDevice(disk: "disk8s2", name: "新加卷", uuid: nil)
        var attempted = Set(AutoMount.recordKeys(first) + AutoMount.recordKeys(second))
        attempted = AutoMount.pruningStale(attempted, devices: [second])
        XCTAssertFalse(AutoMount.isRecorded(first, in: attempted))
        XCTAssertTrue(AutoMount.isRecorded(second, in: attempted))
        XCTAssertEqual(
            AutoMount.candidates(
                devices: [first, second],
                settings: AppSettings(),
                attempted: attempted,
                cooldown: [:],
                inProgress: [],
                explicit: false
            ).map(\.disk),
            ["disk8s1"]
        )
    }

    func testReinsertAfterUnplugIsACandidateAgain() {
        let first = readOnlyDevice(disk: "disk8s1", name: "新加卷", uuid: nil)
        var attempted = Set(AutoMount.recordKeys(first))
        attempted = AutoMount.pruningStale(attempted, devices: [])
        XCTAssertTrue(attempted.isEmpty)
        XCTAssertEqual(
            AutoMount.candidates(
                devices: [first],
                settings: AppSettings(),
                attempted: attempted,
                cooldown: [:],
                inProgress: [],
                explicit: false
            ).map(\.disk),
            ["disk8s1"]
        )
    }

    func testCoalescedScanStillAppliesAutoMount() {
        XCTAssertTrue(AutoMount.shouldApply(scanRequestedAuto: false, coalescedAuto: true))
        XCTAssertTrue(AutoMount.shouldApply(scanRequestedAuto: true, coalescedAuto: false))
        XCTAssertFalse(AutoMount.shouldApply(scanRequestedAuto: false, coalescedAuto: false))
    }

    func testNestedAutoMountOnlyQueuesWhileOuterIsRunning() {
        XCTAssertEqual(AutoMount.admit(running: false), .enter)
        XCTAssertEqual(AutoMount.admit(running: true), .queue)
        XCTAssertTrue(AutoMount.shouldContinue(queued: true))
        XCTAssertFalse(AutoMount.shouldContinue(queued: false))
    }

    func testUnmountedSameLabelSiblingIsLeftoverCandidate() {
        let mounted = readOnlyDevice(disk: "disk4s1", name: "新加卷", uuid: "vol-a")
        var leftover = readOnlyDevice(disk: "disk4s2", name: "新加卷", uuid: "vol-b")
        leftover.isMounted = false
        leftover.isUnmounted = true
        leftover.volume = ""
        XCTAssertTrue(AutoMount.isNameCollisionLeftover(leftover, among: [mounted, leftover]))
        XCTAssertFalse(AutoMount.isNameCollisionLeftover(mounted, among: [mounted, leftover]))
        let targets = AutoMount.targets(
            devices: [mounted, leftover],
            settings: AppSettings(),
            attempted: [],
            cooldown: [:],
            inProgress: [],
            explicit: false
        )
        XCTAssertEqual(Set(targets.map(\.disk)), ["disk4s1", "disk4s2"])
    }

    private func readOnlyDevice(disk: String, name: String, uuid: String?) -> NTFSDevice {
        NTFSDevice(
            disk: disk,
            devicePath: "/dev/\(disk)",
            volume: "/Volumes/\(name)",
            volumeName: name,
            volumeUuid: uuid,
            isReadOnly: true,
            options: "read-only",
            isMounted: true,
            isUnmounted: false,
            canFormat: true,
            capacity: nil
        )
    }
}
