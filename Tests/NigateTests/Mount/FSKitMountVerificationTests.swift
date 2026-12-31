import XCTest
@testable import Nigate

// 用挂载表快照模拟 FSClient / mount / diskutil 已经返回成功后的状态，不操作磁盘。
final class FSKitMountVerificationTests: XCTestCase {
    private let path = "/dev/disk6s1"
    private let rw = "/dev/disk6s1 on /Volumes/1TB SSD (NigateNTFS, local, nodev, fskit)"
    private let ro = "/dev/disk6s1 on /Volumes/1TB SSD (nigatentfs, local, read-only, fskit)"

    @MainActor
    private func verify(_ snapshots: [String?], failureKey: String? = nil,
                        file: StaticString = #filePath, line: UInt = #line) async -> Int {
        let name = "1TB SSD"
        var reads = 0
        do {
            try await FSKitMountService.assertMountedReadWrite(devicePath: path, name: name, interval: .zero) {
                let snapshot = snapshots[min(reads, snapshots.count - 1)]
                reads += 1
                return snapshot.map(MountTable.parse)
            }
            if failureKey != nil { XCTFail("读写校验不应成功", file: file, line: line) }
        } catch AppError.userMessage(let message) {
            if let failureKey {
                XCTAssertEqual(message, L10n.t(failureKey, ["name": name]), file: file, line: line)
            } else {
                XCTFail(message, file: file, line: line)
            }
        } catch {
            XCTFail("意外错误：\(error)", file: file, line: line)
        }
        return reads
    }

    @MainActor
    func testWaitsForStableReadWriteOnExactDevice() async {
        let unrelated = "/dev/disk6s10 on /Volumes/Other (nigatentfs, local, read-only, fskit)"
        let reads = await verify(["", ro, unrelated + "\n" + rw])
        XCTAssertEqual(reads, 5)
    }

    @MainActor
    func testBriefReadWriteThenReadOnlyIsNotSuccess() async {
        let reads = await verify([rw, rw, ro], failureKey: "messages.fsKitMountReadOnlyFallback")
        XCTAssertEqual(reads, 7)
    }

    @MainActor
    func testNativeReadOnlyFallbackIsReportedAsReadOnly() async {
        let native = "/dev/disk6s1 on /Volumes/1TB SSD (ntfs, local, read-only, fskit)"
        _ = await verify([native], failureKey: "messages.fsKitMountReadOnlyFallback")
    }

    @MainActor
    func testWrongDriverDeviceOrAmbiguousRowsAreNotSuccess() async {
        for output in [
            "", "not a mount table",
            "/dev/disk6s10 on /Volumes/1TB SSD (nigatentfs, local, fskit)",
            "/dev/disk6s1 on /Volumes/1TB SSD (exfat, local, fskit)",
            "/dev/disk6s1 on /Volumes/1TB SSD (xntfs, local, fskit)",
            "/dev/disk6s1 on /Volumes/1TB SSD (macfuse, local)",
            ro + "\n" + rw
        ] {
            _ = await verify([output], failureKey: "messages.fsKitMountUnverified")
        }
    }

    @MainActor
    func testNewMountPointAndDisappearanceRestartVerification() async {
        let moved = "/dev/disk6s1 on /Volumes/1TB SSD 1 (nigatentfs, local, fskit)"
        let reads = await verify([rw, rw, moved, "", moved])
        XCTAssertEqual(reads, 7)
    }

    @MainActor
    func testFailedMountTableReadDoesNotReuseEarlierObservations() async {
        let reads = await verify([rw, rw, nil], failureKey: "messages.fsKitMountUnverified")
        XCTAssertEqual(reads, 3)
    }
}
