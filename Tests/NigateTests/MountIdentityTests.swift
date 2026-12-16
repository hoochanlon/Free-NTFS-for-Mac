import XCTest
@testable import Nigate

final class MountIdentityTests: XCTestCase {
    func testDuplicateMountLinesCollapseAndKeepReadWrite() {
        let readOnly = sample(disk: "disk5s1", name: "Samsung USB", readOnly: true, uuid: nil)
        var readWrite = sample(disk: "disk5s1", name: "Samsung USB", readOnly: false, uuid: "vol-samsung")
        readWrite.volumeUuid = "vol-samsung"
        let sandisk = sample(disk: "disk4s2", name: "SanDisk 32G", readOnly: false, uuid: "vol-sandisk")

        let collapsed = DeviceScanner.collapsingDuplicates([sandisk, readOnly, readWrite])
        XCTAssertEqual(collapsed.map(\.disk).sorted(), ["disk4s2", "disk5s1"])
        let samsung = collapsed.first { $0.disk == "disk5s1" }
        XCTAssertEqual(samsung?.isReadWrite, true)
        XCTAssertEqual(samsung?.volumeUuid, "vol-samsung")
    }

    func testSameLabelDifferentPartitionsDoNotCollapse() {
        let first = sample(disk: "disk8s1", name: "新加卷", readOnly: true, uuid: "vol-a")
        let second = sample(disk: "disk8s2", name: "新加卷", readOnly: true, uuid: "vol-b")
        XCTAssertFalse(first.sameMount(as: second))
        XCTAssertTrue(first.isDistinctPartition(from: second))
        let collapsed = DeviceScanner.collapsingDuplicates([first, second])
        XCTAssertEqual(collapsed.map(\.disk).sorted(), ["disk8s1", "disk8s2"])
    }

    func testWholeDiskSuperfloppyDoesNotCollapseWithPartition() {
        let whole = sample(disk: "disk8", name: "移动临时存储", readOnly: true, uuid: nil)
        let part = sample(disk: "disk5s1", name: "移动临时存储", readOnly: true, uuid: nil)
        XCTAssertTrue(whole.isDistinctPartition(from: part))
        XCTAssertFalse(whole.sameMount(as: part))
        let collapsed = DeviceScanner.collapsingDuplicates([whole, part])
        XCTAssertEqual(Set(collapsed.map(\.disk)), ["disk5s1", "disk8"])
    }

    func testVentoyWholeDiskShadowIsDroppedWhenPartitionsExist() {
        let whole = sample(disk: "disk4", name: "Not applicable (no file system)", readOnly: true, uuid: nil)
        let first = sample(disk: "disk4s1", name: "新加卷", readOnly: true, uuid: "vol-a")
        let second = sample(disk: "disk4s2", name: "新加卷", readOnly: true, uuid: "vol-b")
        let kept = DeviceScanner.droppingShadowWholeDisks([whole, first, second])
        XCTAssertEqual(kept.map(\.disk).sorted(), ["disk4s1", "disk4s2"])
    }

    func testSuperfloppyWholeDiskIsKeptWithoutPartitions() {
        let whole = sample(disk: "disk8", name: "移动临时存储", readOnly: true, uuid: nil)
        XCTAssertEqual(DeviceScanner.droppingShadowWholeDisks([whole]).map(\.disk), ["disk8"])
    }

    func testRepeatedSuccessToastIsSuppressed() {
        let now = Date()
        var recent: [String: Date] = [:]
        let message = "设备 Samsung USB 已成功挂载为读写模式"
        XCTAssertTrue(ToastDedup.shouldPresent(message, recent: recent, now: now))
        recent[message] = now
        XCTAssertFalse(ToastDedup.shouldPresent(message, recent: recent, now: now.addingTimeInterval(3)))
        XCTAssertTrue(ToastDedup.shouldPresent(
            "设备 SanDisk 32G 已成功挂载为读写模式",
            recent: recent,
            now: now.addingTimeInterval(3)
        ))
        XCTAssertTrue(ToastDedup.shouldPresent(message, recent: recent, now: now.addingTimeInterval(ToastDedup.window)))
    }

    private func sample(disk: String, name: String, readOnly: Bool, uuid: String?) -> NTFSDevice {
        NTFSDevice(
            disk: disk,
            devicePath: "/dev/\(disk)",
            volume: "/Volumes/\(name)",
            volumeName: name,
            volumeUuid: uuid,
            isReadOnly: readOnly,
            options: readOnly ? "read-only" : "local",
            isMounted: true,
            isUnmounted: false,
            canFormat: true,
            capacity: nil
        )
    }
}
