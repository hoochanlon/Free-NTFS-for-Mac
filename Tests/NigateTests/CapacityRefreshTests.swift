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
        func activities(_ devices: [NTFSDevice], samples: [String: Capacity]) -> [String: DiskActivityKind] {
            var sampler = CapacityActivitySampler()
            return sampler.activities(devices, samples: samples)
        }
        let deleted = cap(available: 8_200_000_000)
        let written = cap(available: 4_200_000_000)
        XCTAssertEqual(
            activities([device], samples: [device.devicePath: deleted])[device.devicePath],
            .deleting
        )
        XCTAssertEqual(
            activities([device], samples: [device.devicePath: written])[device.devicePath],
            .writing
        )
        XCTAssertTrue(activities([device], samples: [device.devicePath: device.capacity!]).isEmpty)
        XCTAssertTrue(activities([sample(mounted: false, capacity: cap(available: 6_420_000_000))], samples: ["/dev/disk5s2": deleted]).isEmpty)
        XCTAssertEqual(DiskActivity.merge([.writing, .deleting]), .deleting)
        XCTAssertEqual(DiskActivity.merge([.writing, .idle]), .writing)
        let tiny = cap(available: device.capacity!.available + 80_000)
        XCTAssertTrue(activities([device], samples: [device.devicePath: tiny]).isEmpty)
        let smallDelete = cap(available: device.capacity!.available + DiskActivity.threshold)
        XCTAssertEqual(
            activities([device], samples: [device.devicePath: smallDelete])[device.devicePath],
            .deleting
        )
    }

    func testSmallChangesAccumulateIndependentlyPerDevice() {
        var sampler = CapacityActivitySampler()
        let initial: Int64 = 6_420_000_000
        var deleting = sample(disk: "disk4s2", mounted: true, capacity: cap(available: initial))
        var writing = sample(disk: "disk5s2", mounted: true, capacity: cap(available: initial))
        for step in 1...4 {
            let deleted = cap(available: initial + Int64(step) * 80_000)
            let written = cap(available: initial - Int64(step) * 80_000)
            let activities = sampler.activities([deleting, writing], samples: [
                deleting.devicePath: deleted, writing.devicePath: written
            ])
            if step < 4 {
                XCTAssertTrue(activities.isEmpty)
            } else {
                XCTAssertEqual(activities[deleting.devicePath], .deleting)
                XCTAssertEqual(activities[writing.devicePath], .writing)
            }
            deleting.capacity = deleted
            writing.capacity = written
        }
        sampler.keepMounted([writing.devicePath])
        let next = cap(available: initial + 400_000)
        XCTAssertTrue(sampler.activities([deleting], samples: [deleting.devicePath: next]).isEmpty)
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
        tracker.note(.writing, for: "/dev/disk4s2", at: start.addingTimeInterval(1))
        XCTAssertEqual(tracker.kind(for: "/dev/disk4s2", at: start.addingTimeInterval(2)), .deleting)
        XCTAssertEqual(tracker.kind(for: "/dev/disk4s2", at: start.addingTimeInterval(3)), .writing)
        tracker.note(.writing, for: "/dev/disk5s2", at: start)
        XCTAssertEqual(tracker.fleetKind(at: start.addingTimeInterval(1), ioBusy: false), .deleting)
        XCTAssertEqual(tracker.fleetKind(at: start.addingTimeInterval(3), ioBusy: true), .writing)
        XCTAssertEqual(tracker.fleetKind(at: start.addingTimeInterval(3), ioBusy: false), .writing)
        XCTAssertEqual(tracker.fleetKind(at: start.addingTimeInterval(4), ioBusy: false), .idle)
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
