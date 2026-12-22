import XCTest
@testable import Nigate

@MainActor
final class MountServiceCancellationTests: XCTestCase {
    private let steps: [VolumeUnmount.Attempt] = [
        .init(channel: .diskutil, path: "mock", privileged: false),
        .init(channel: .diskutil, path: "mock", privileged: true),
        .init(channel: .umount, path: "mock", privileged: true)
    ]

    func testCancellationStopsBothUnmountLoops() async throws {
        for cancelAt in [2, 5] {
            var rounds = 0
            var checks = 0
            var calls: [VolumeUnmount.Attempt] = []
            do {
                try await MountService.unmountUntilGone(
                    failure: "mock",
                    attempts: { rounds += 1; return self.steps },
                    isPresent: { checks += 1; return true },
                    perform: { step in
                        calls.append(step)
                        if calls.count == cancelAt { throw AppError.cancelled }
                        throw AppError.failed("busy")
                    }
                )
                XCTFail("取消不能当作卸载成功")
            } catch AppError.cancelled {
                XCTAssertEqual(calls, Array((steps + steps).prefix(cancelAt)))
                XCTAssertEqual(rounds, cancelAt == 2 ? 1 : 2)
                XCTAssertEqual(checks, cancelAt + rounds - 1)
            }
        }
    }

    func testCancellationTextStillRetriesAndPreservesLastFailure() async throws {
        var rounds = 0
        var calls = 0
        do {
            try await MountService.unmountUntilGone(
                failure: "mock",
                attempts: { rounds += 1; return self.steps },
                isPresent: { true },
                perform: { _ in
                    calls += 1
                    throw AppError.failed("用户取消 user cancelled \(calls)")
                }
            )
            XCTFail("挂载记录仍在，应报告最后一次失败")
        } catch AppError.failed(let message) {
            XCTAssertEqual(rounds, 4)
            XCTAssertEqual(calls, 4 * steps.count)
            XCTAssertEqual(message, "用户取消 user cancelled \(calls)")
        }
    }

    func testUnreadableMountTableIsNotAnUnmountedVolume() throws {
        let root = "/dev/disk3s1s1 on / (apfs, sealed, local, read-only)\n"
        let valid = ShellResult(stdout: root, stderr: "", status: 0)
        XCTAssertTrue(try MountTable.snapshot(valid).isEmpty)
        for invalid in [ShellResult(stdout: root, stderr: "failed", status: 1),
                        ShellResult(stdout: "", stderr: "", status: 0),
                        ShellResult(stdout: "partial", stderr: "", status: 0),
                        ShellResult(stdout: root + "/dev/disk4s1 on /Volumes/USB (ntfs,", stderr: "", status: 0)] {
            XCTAssertThrowsError(try MountTable.snapshot(invalid))
        }
    }

    func testFailedStateReadAndTimeoutStopBeforeFallback() async throws {
        for failRead in [true, false] {
            var calls = 0
            do {
                try await MountService.unmountUntilGone(
                    failure: "mock",
                    attempts: { self.steps },
                    isPresent: {
                        if failRead && calls > 0 { throw AppError.failed("mount unavailable") }
                        return true
                    },
                    perform: { _ in
                        calls += 1
                        if !failRead { throw AppError.timeout("timeout") }
                    }
                )
                XCTFail("挂载状态未知不能当作已成功")
            } catch AppError.failed(let reason) {
                XCTAssertTrue(failRead)
                XCTAssertEqual(reason, "mount unavailable")
            } catch AppError.timeout {
                XCTAssertFalse(failRead)
            }
            XCTAssertEqual(calls, 1)
        }
    }

    func testTaskCancellationStopsBeforeNextUnmountChannel() async throws {
        var calls = 0
        do {
            try await MountService.unmountUntilGone(
                failure: "mock",
                attempts: { self.steps },
                isPresent: { true },
                perform: { _ in
                    calls += 1
                    throw CancellationError()
                }
            )
            XCTFail("任务取消后不能切换命令通道")
        } catch is CancellationError { }
        XCTAssertEqual(calls, 1)
    }

    func testDisappearingMountStillEndsRetry() async throws {
        var calls = 0
        try await MountService.unmountUntilGone(
            failure: "mock",
            attempts: { calls == 0 ? self.steps : nil },
            isPresent: { calls < 2 },
            perform: { _ in
                calls += 1
                if calls == 1 { throw AppError.failed("busy") }
            }
        )
        XCTAssertEqual(calls, 2)
    }
}
