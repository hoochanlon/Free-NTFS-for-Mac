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
            .generalActivity
        )
        XCTAssertTrue(activities([device], samples: [device.devicePath: device.capacity!]).isEmpty)
        XCTAssertTrue(activities([sample(mounted: false, capacity: cap(available: 6_420_000_000))], samples: ["/dev/disk5s2": deleted]).isEmpty)
        XCTAssertEqual(DiskActivity.merge([.generalActivity, .deleting]), .deleting)
        XCTAssertEqual(DiskActivity.merge([.generalActivity, .idle]), .generalActivity)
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
                XCTAssertEqual(activities[writing.devicePath], .generalActivity)
            }
            deleting.capacity = deleted
            writing.capacity = written
        }
        sampler.keepMounted([writing.devicePath])
        let next = cap(available: initial + 400_000)
        XCTAssertTrue(sampler.activities([deleting], samples: [deleting.devicePath: next]).isEmpty)
    }

    func testRemountDoesNotTreatUsedDropAsDelete() {
        var sampler = CapacityActivitySampler()
        let device = sample(mounted: true, capacity: cap(available: 6_420_000_000))
        let sibling = sample(disk: "disk4s2", mounted: true, capacity: cap(available: 6_420_000_000))
        XCTAssertTrue(sampler.activities([device, sibling], samples: [
            device.devicePath: device.capacity!,
            sibling.devicePath: sibling.capacity!
        ]).isEmpty)
        sampler.forget([device.devicePath])
        let remounted = cap(available: 8_200_000_000)
        XCTAssertTrue(sampler.activities([device, sibling], samples: [
            device.devicePath: remounted
        ]).isEmpty)
        let siblingDelete = cap(available: 8_200_000_000)
        XCTAssertEqual(
            sampler.activities([device, sibling], samples: [sibling.devicePath: siblingDelete])[sibling.devicePath],
            .deleting
        )
        let laterDelete = cap(available: 8_500_000_000)
        XCTAssertEqual(
            sampler.activities([device], samples: [device.devicePath: laterDelete])[device.devicePath],
            .deleting
        )
    }

    func testDeleteHoldOutlivesSingleSampleAndCoversIostat() {
        var tracker = DiskActivityTracker()
        let start = Date(timeIntervalSince1970: 1_000)
        let disk4 = "/dev/disk4s2"
        let disk5 = "/dev/disk5s2"
        tracker.note(.deleting, for: disk4, at: start)
        XCTAssertEqual(tracker.kind(for: disk4, at: start.addingTimeInterval(1)), .deleting)
        XCTAssertEqual(tracker.fleetKind(at: start.addingTimeInterval(1), ioBusy: true), .deleting)
        XCTAssertEqual(tracker.kind(for: disk4, at: start.addingTimeInterval(3)), .idle)
        tracker.note(.deleting, for: disk4, at: start)
        tracker.note(.generalActivity, for: disk4, at: start.addingTimeInterval(1))
        XCTAssertEqual(tracker.kind(for: disk4, at: start.addingTimeInterval(2)), .generalActivity)
        tracker.note(.deleting, for: disk4, at: start.addingTimeInterval(1.2))
        XCTAssertEqual(tracker.kind(for: disk4, at: start.addingTimeInterval(2)), .generalActivity)

        var mixed = DiskActivityTracker()
        mixed.note(.deleting, for: disk4, at: start)
        mixed.note(.generalActivity, for: disk5, at: start)
        XCTAssertEqual(mixed.kind(for: disk4, at: start.addingTimeInterval(1)), .deleting)
        XCTAssertEqual(mixed.fleetKind(at: start.addingTimeInterval(1), ioBusy: false), .deleting)
        // 删除与写入同刻记下时，过期后只剩 iostat；剩余写入不能被已过期的删除盖住。
        XCTAssertEqual(mixed.fleetKind(at: start.addingTimeInterval(3), ioBusy: true), .generalActivity)
        XCTAssertEqual(mixed.fleetKind(at: start.addingTimeInterval(3), ioBusy: false), .idle)
        XCTAssertEqual(mixed.nextExpiry(at: start.addingTimeInterval(1)), start.addingTimeInterval(DiskActivity.hold))
        mixed.keepMounted([disk5])
        XCTAssertEqual(mixed.kind(for: disk4, at: start.addingTimeInterval(1)), .idle)
        XCTAssertNil(mixed.nextExpiry(at: start.addingTimeInterval(3)))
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
