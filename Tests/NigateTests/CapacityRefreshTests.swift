import XCTest
@testable import Nigate

final class CapacityRefreshTests: XCTestCase {
    func testNoSampleLeavesListUntouched() {
        let device = sample(mounted: true, capacity: cap(available: 6_420_000_000))
        XCTAssertNil(CapacityRefresh.applying([device], samples: [:]))
    }

    func testSameCapacityDoesNotPublish() {
        let capacity = cap(available: 6_420_000_000)
        let device = sample(mounted: true, capacity: capacity)
        XCTAssertNil(CapacityRefresh.applying([device], samples: [device.devicePath: capacity]))
    }

    func testMountedCardTakesNewAvailable() {
        let device = sample(mounted: true, capacity: cap(available: 6_420_000_000))
        let next = cap(available: 8_200_000_000)
        let applied = CapacityRefresh.applying([device], samples: [device.devicePath: next])
        XCTAssertEqual(applied?.map(\.capacity), [next])
    }

    func testUnmountedCardIgnoresSample() {
        let device = sample(mounted: false, capacity: cap(available: 6_420_000_000))
        XCTAssertNil(CapacityRefresh.applying([device], samples: [device.devicePath: cap(available: 8_200_000_000)]))
    }

    func testUsedDropIsDeleteAndUsedRiseIsWrite() {
        let device = sample(mounted: true, capacity: cap(available: 6_420_000_000))
        let deleted = cap(available: 8_200_000_000)
        let written = cap(available: 4_200_000_000)
        XCTAssertEqual(
            CapacityRefresh.activities([device], samples: [device.devicePath: deleted])[device.devicePath],
            .deleting
        )
        XCTAssertEqual(
            CapacityRefresh.activities([device], samples: [device.devicePath: written])[device.devicePath],
            .writing
        )
        XCTAssertTrue(CapacityRefresh.activities([device], samples: [device.devicePath: device.capacity!]).isEmpty)
        XCTAssertTrue(CapacityRefresh.activities([sample(mounted: false, capacity: cap(available: 6_420_000_000))], samples: ["/dev/disk5s2": deleted]).isEmpty)
        XCTAssertEqual(DiskActivity.merge([.writing, .deleting]), .deleting)
        XCTAssertEqual(DiskActivity.merge([.writing, .idle]), .writing)
        let tiny = cap(available: device.capacity!.available + 80_000)
        XCTAssertTrue(CapacityRefresh.activities([device], samples: [device.devicePath: tiny]).isEmpty)
        let smallDelete = cap(available: device.capacity!.available + DiskActivity.threshold)
        XCTAssertEqual(
            CapacityRefresh.activities([device], samples: [device.devicePath: smallDelete])[device.devicePath],
            .deleting
        )
    }

    func testDeleteHoldOutlivesSingleSampleAndCoversIostat() {
        var tracker = DiskActivityTracker()
        let start = Date(timeIntervalSince1970: 1_000)
        tracker.note(.deleting, for: "/dev/disk4s2", at: start)
        XCTAssertEqual(tracker.kind(for: "/dev/disk4s2", at: start.addingTimeInterval(1)), .deleting)
        XCTAssertEqual(tracker.fleetKind(at: start.addingTimeInterval(1), ioBusy: true), .deleting)
        XCTAssertEqual(tracker.kind(for: "/dev/disk4s2", at: start.addingTimeInterval(3)), .idle)
        tracker.note(.writing, for: "/dev/disk4s2", at: start)
        tracker.note(.deleting, for: "/dev/disk4s2", at: start)
        XCTAssertEqual(tracker.kind(for: "/dev/disk4s2", at: start.addingTimeInterval(1)), .deleting)
        tracker.note(.writing, for: "/dev/disk5s2", at: start)
        XCTAssertEqual(tracker.fleetKind(at: start.addingTimeInterval(1), ioBusy: false), .deleting)
        XCTAssertEqual(tracker.fleetKind(at: start.addingTimeInterval(3), ioBusy: true), .writing)
        XCTAssertEqual(tracker.fleetKind(at: start.addingTimeInterval(3), ioBusy: false), .idle)
        XCTAssertEqual(tracker.nextExpiry(at: start.addingTimeInterval(1)), start.addingTimeInterval(DiskActivity.hold))
        tracker.keepMounted(["/dev/disk5s2"])
        XCTAssertEqual(tracker.kind(for: "/dev/disk4s2", at: start.addingTimeInterval(1)), .idle)
        XCTAssertNil(tracker.nextExpiry(at: start.addingTimeInterval(3)))
    }

    func testOtherCardsStayPut() {
        let stale = sample(disk: "disk5s2", mounted: true, capacity: cap(available: 6_420_000_000))
        let other = sample(disk: "disk4s1", mounted: true, capacity: cap(available: 127_790_000_000))
        let next = cap(available: 8_200_000_000)
        let applied = CapacityRefresh.applying([other, stale], samples: [stale.devicePath: next])
        XCTAssertEqual(applied?.map(\.devicePath), [other.devicePath, stale.devicePath])
        XCTAssertEqual(applied?[0].capacity, other.capacity)
        XCTAssertEqual(applied?[1].capacity, next)
    }

    private func cap(available: Int64) -> Capacity {
        let total: Int64 = 30_550_000_000
        return Capacity(total: total, used: total - available, available: available)
    }

    private func sample(disk: String = "disk5s2", mounted: Bool, capacity: Capacity) -> NTFSDevice {
        NTFSDevice(
            disk: disk,
            devicePath: "/dev/\(disk)",
            volume: mounted ? "/Volumes/SanDisk 32G" : "",
            volumeName: "SanDisk 32G",
            volumeUuid: nil,
            partitionUuid: nil,
            isReadOnly: false,
            options: "",
            isMounted: mounted,
            isUnmounted: !mounted,
            canFormat: true,
            capacity: capacity
        )
    }
}
