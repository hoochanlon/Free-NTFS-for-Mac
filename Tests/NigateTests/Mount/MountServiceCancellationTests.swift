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
