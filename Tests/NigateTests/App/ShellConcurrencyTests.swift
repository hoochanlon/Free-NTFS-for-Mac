import Darwin
import XCTest
@testable import Nigate

@MainActor
final class ShellConcurrencyTests: XCTestCase {
    func testParallelProcessesDrainBothPipesAndKeepResultsSeparate() async throws {
        // 两路分别超过管道容量，等到退出再读会死锁。不同进程的返回码和内容不能串台。
        try await withThrowingTaskGroup(of: (Int, ShellResult).self) { group in
            for id in 1...6 {
                group.addTask {
                    let result = try await Shell.run("/usr/bin/awk", [
                        "BEGIN { for (i=0;i<32768;i++) { print \"out\(id)\"; print \"err\(id)\" > \"/dev/stderr\" }; exit \(id) }"
                    ], timeout: 8)
                    return (id, result)
                }
            }
            var completed = Set<Int>()
            for try await (id, result) in group {
                XCTAssertEqual(result.status, Int32(id))
                XCTAssertTrue(result.stdout == String(repeating: "out\(id)\n", count: 32768))
                XCTAssertTrue(result.stderr == String(repeating: "err\(id)\n", count: 32768))
                completed.insert(id)
            }
            XCTAssertEqual(completed.count, 6)
        }
    }

    func testFullDuplexInputAndEarlyInputClose() async throws {
        let data = Data(String(repeating: "sample\n", count: 32768).utf8)
        let echo = try await Shell.run("/bin/cat", timeout: 5, standardInput: data)
        XCTAssertTrue(echo.ok)
        XCTAssertTrue(Data(echo.stdout.utf8) == data)
        let early = try await Shell.run("/usr/bin/true", timeout: 5, standardInput: data)
        XCTAssertTrue(early.ok)
    }

    func testTimeoutWinsEvenWhenChildTerminatesCleanlyOrIgnoresTerm() async throws {
        for trap in ["exit 0", ""] {
            do {
                _ = try await Shell.run("/bin/sh", ["-c", "trap '\(trap)' TERM; while :; do :; done"], timeout: 0.2)
                XCTFail("超时不能变成正常退出或普通错误码")
            } catch AppError.timeout { }
        }
        let again = try await Shell.run("/bin/echo", ["ready"])
        XCTAssertEqual(again.text, "ready")
    }

    func testCancellationDoesNotDisturbParallelCommand() async throws {
        let slow = Task { try await Shell.run("/bin/sleep", ["5"], timeout: 3) }
        async let other = Shell.run("/bin/echo", ["other"])
        try await Task.sleep(for: .milliseconds(100))
        slow.cancel()
        do {
            _ = try await slow.value
            XCTFail("已取消的命令不能报告成功")
        } catch is CancellationError { }
        let result = try await other
        XCTAssertEqual(result.text, "other")
    }

    func testCancellationBeforeLaunchPreventsWorkEvenForProtectedCommands() async throws {
        for interrupt in [true, false] {
            let task = Task { @MainActor in
                try await Shell.run("/bin/echo", ["unexpected"], interruptOnCancel: interrupt)
            }
            // 不让出 MainActor，确保取消发生在命令启动前。
            task.cancel()
            do {
                _ = try await task.value
                XCTFail("任务取消后不应再启动命令")
            } catch is CancellationError { }
        }
    }

    func testExitedParentDoesNotWaitForBackgroundPipeOwner() async throws {
        let start = ContinuousClock.now
        let result = try await Shell.run("/bin/sh", ["-c", "sleep 3 & printf done"], timeout: 1)
        XCTAssertEqual(result.stdout, "done")
        XCTAssertLessThan(start.duration(to: .now), .seconds(2))
    }

    func testInstanceLockRejectsBadPathAndClosesOnExec() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        XCTAssertThrowsError(try InstanceLock.openLock(at: url.appendingPathComponent("missing")))
        let fd = try XCTUnwrap(InstanceLock.openLock(at: url))
        defer { close(fd); try? FileManager.default.removeItem(at: url) }
        XCTAssertEqual(fcntl(fd, F_GETFD) & FD_CLOEXEC, FD_CLOEXEC)
        XCTAssertNil(try InstanceLock.openLock(at: url))
    }

    func testSeparateProcessContendsUntilLockReleased() async throws {
        guard Shell.trustedExecutable("/usr/bin/perl") != nil else { throw XCTSkip("系统没有 perl") }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        func compete() async throws -> Int32 {
            let script = #"open my $fh, '+<', $ARGV[0] or die $!; exit(flock($fh, LOCK_EX | LOCK_NB) ? 0 : 2)"#
            return try await Shell.run("/usr/bin/perl", ["-MFcntl=:flock", "-e", script, url.path]).status
        }
        do {
            let fd = try XCTUnwrap(InstanceLock.openLock(at: url))
            defer { close(fd) }
            let locked = try await compete()
            XCTAssertEqual(locked, 2)
        }
        let released = try await compete()
        XCTAssertEqual(released, 0)
    }
}
