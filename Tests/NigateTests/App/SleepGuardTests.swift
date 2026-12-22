import XCTest
@testable import Nigate

final class SleepGuardTests: XCTestCase {
    func testIgnoresIostatHeaders() {
        let text = """
                      disk4
            KB/t  tps  MB/s
        """
        XCTAssertTrue(SleepIOStats.numericRows(in: text).isEmpty)
    }

    func testParsesDeviceRows() {
        let text = [
            "           16.00    0  0.00 ",
            "           16.00  417  6.51 ",
            "           12.50   24  0.30"
        ].joined(separator: "\n")
        let rows = SleepIOStats.numericRows(in: text)
        XCTAssertEqual(rows.count, 3)
        XCTAssertFalse(SleepIOStats.isBusy(rows[0]))
        XCTAssertTrue(SleepIOStats.isBusy(rows[1]))
        XCTAssertTrue(SleepIOStats.isBusy(rows[2]))
    }

    func testIdleMetadataDoesNotTriggerDiskActivity() {
        XCTAssertFalse(SleepIOStats.isBusy([16, 1, 0.01]))
        XCTAssertFalse(SleepIOStats.isBusy([16, 7, 0.09]))
    }

    func testCopyThroughputCountsAsBusy() {
        XCTAssertTrue(SleepIOStats.isBusy([32, 40, 1.2]))
        XCTAssertTrue(SleepIOStats.isBusy([16, 8, 0.0]))
        XCTAssertTrue(SleepIOStats.isBusy([64, 0, 0.1]))
    }

    @MainActor
    private final class Probe {
        var handlers: [SleepGuard.IostatHandler] = []
        var stops = 0
        var holds: [Bool] = []
        var changes: [Set<String>] = []

        func makeGuard() -> SleepGuard {
            let sut = SleepGuard(launchIostat: { _, handler in
                self.handlers.append(handler)
                return { self.stops += 1 }
            }, hold: { self.holds.append($0) })
            sut.onDiskActivityChange = { self.changes.append($0) }
            return sut
        }
    }

    @MainActor
    func testDiskActivityOnlyReusesSamplerAcrossModesAndReportsEachCompleteRow() throws {
        let probe = Probe()
        let sut = probe.makeGuard()
        defer { sut.stop() }
        sut.setMode(.off, disks: ["disk4", "disk5"])
        XCTAssertTrue(probe.handlers.isEmpty)
        sut.setDiskActivityMonitoring(true)
        sut.setDiskActivityMonitoring(true)
        let send = try XCTUnwrap(probe.handlers.first)
        // 系统表头的顺序不一定和请求顺序一致，首行是开机均值。
        send(.output("        disk5          disk4\n KB/t tps MB/s  KB/t tps MB/s\n27.80 753 20.43 16 0 0\n16 0 0 16 8 0"))
        XCTAssertTrue(probe.changes.isEmpty)
        send(.output("\n16 8 0 16 0 0\n16 7 0.09 16 0 0\n"))
        XCTAssertEqual(probe.changes, [["disk4"], ["disk4", "disk5"]])
        // disk4 暂停两秒后继续，disk5 独立结束；即使仍有磁盘活动，也要通知活跃磁盘数量变化。
        send(.output("16 0 0 16 417 6.51\n16 0 0 16 8 0\n16 0 0 16 8 0\n"))
        XCTAssertEqual(probe.changes, [["disk4"], ["disk4", "disk5"], ["disk4"]])
        send(.output("16 0 0 16 0 0\n16 0 0 16 0 0\n16 0 0 16 0 0\n"))
        XCTAssertEqual(probe.changes.last, [])
        XCTAssertTrue(probe.holds.isEmpty)

        sut.setMode(.always, disks: ["disk5", "disk4"])
        send(.output("16 0 0 64 0 0.1\n16 0 0 64 0 0.1\n"))
        XCTAssertTrue(sut.hasDiskActivity)
        sut.setDiskActivityMonitoring(false)
        XCTAssertEqual(probe.changes, [["disk4"], ["disk4", "disk5"], ["disk4"], [], ["disk4"], []])
        XCTAssertEqual(probe.holds, [true])
        XCTAssertEqual(probe.handlers.count, 1)
        XCTAssertEqual(probe.stops, 1)
    }

    @MainActor
    func testSmartHoldAndReportingAreIndependent() throws {
        let probe = Probe()
        let sut = probe.makeGuard()
        defer { sut.stop() }
        sut.setMode(.smart, disks: ["disk4"])
        let send = try XCTUnwrap(probe.handlers.first)
        send(.output("16 100 1\n16 8 0\n16 0 0\n"))
        XCTAssertTrue(probe.changes.isEmpty)
        XCTAssertTrue(probe.holds.isEmpty)
        sut.setDiskActivityMonitoring(true)
        send(.output("16 8 0\n"))
        XCTAssertTrue(sut.hasDiskActivity)
        XCTAssertTrue(probe.holds.isEmpty)
        sut.setMode(.smart, disks: ["disk4"])
        send(.output("16 8 0\n"))
        XCTAssertEqual(probe.holds, [true])
        sut.setDiskActivityMonitoring(false)
        XCTAssertFalse(sut.hasDiskActivity)
        send(.output("16 0 0\n16 8 0\n16 0 0\n"))
        XCTAssertEqual(probe.changes, [["disk4"], []])
        sut.setDiskActivityMonitoring(true)
        send(.output("16 8 0\n16 0 0\n16 0 0\n16 0 0\n"))
        XCTAssertEqual(probe.changes, [["disk4"], [], ["disk4"], []])
        XCTAssertEqual(probe.holds, [true]) // 灯灭不立即释放断言
        sut.setMode(.off, disks: ["disk4"])
        XCTAssertEqual(probe.holds, [true, false])
        XCTAssertEqual(probe.handlers.count, 1)
        XCTAssertEqual(probe.stops, 0)
    }

    @MainActor
    func testDiskChangeExitAndStopInvalidateOldCallbacks() throws {
        let probe = Probe()
        let sut = probe.makeGuard()
        sut.setDiskActivityMonitoring(true)
        XCTAssertTrue(probe.handlers.isEmpty)
        sut.setMode(.smart, disks: ["disk4"])
        let first = try XCTUnwrap(probe.handlers.last)
        first(.output("16 0 0\n16 8 0\n16 8 0\n"))
        sut.setMode(.smart, disks: ["disk5"])
        XCTAssertEqual(probe.holds, [true, false])
        XCTAssertEqual(probe.changes, [["disk4"], []])
        let second = try XCTUnwrap(probe.handlers.last)
        second(.output("16 8 0\n"))
        first(.output("16 8 0\n"))
        first(.exited)
        XCTAssertFalse(sut.hasDiskActivity)
        second(.output("16 8 0\n"))
        XCTAssertTrue(sut.hasDiskActivity)
        second(.exited)
        XCTAssertFalse(sut.hasDiskActivity)
        XCTAssertEqual(probe.handlers.count, 3)
        let third = try XCTUnwrap(probe.handlers.last)
        third(.output("16 8 0\n16 8 0\n"))
        second(.output("16 0 0\n"))
        XCTAssertTrue(sut.hasDiskActivity)
        XCTAssertEqual(probe.holds, [true, false])
        sut.setMode(.smart, disks: [])
        XCTAssertFalse(sut.hasDiskActivity)
        XCTAssertEqual(probe.stops, 3)

        sut.setMode(.off, disks: ["disk5"])
        let last = try XCTUnwrap(probe.handlers.last)
        last(.output("16 0 0\n16 8 0\n"))
        XCTAssertTrue(sut.hasDiskActivity)
        sut.stop()
        last(.exited)
        last(.output("16 8 0\n"))
        sut.setMode(.smart, disks: ["disk5"])
        sut.setDiskActivityMonitoring(true)
        XCTAssertFalse(sut.hasDiskActivity)
        XCTAssertEqual(probe.handlers.count, 4)
        XCTAssertEqual(probe.stops, 4)
    }

    @MainActor
    func testDeviceScanDoesNotKeepOtherDisksBusy() throws {
        let probe = Probe()
        let sut = probe.makeGuard()
        defer { sut.stop() }
        sut.setMode(.off, disks: ["disk4", "disk5", "disk6"])
        sut.setDiskActivityMonitoring(true)
        let send = try XCTUnwrap(probe.handlers.first)
        send(.output("""
                disk4          disk5          disk6
         KB/t tps MB/s  KB/t tps MB/s  KB/t tps MB/s
        16 0 0 16 0 0 16 0 0
        16 8 0 16 8 0 16 8 0
        """ + "\n"))
        XCTAssertEqual(sut.activeDisks, ["disk4", "disk5", "disk6"])

        sut.setDiskActivitySuspended(true)
        sut.setDiskActivitySuspended(true)
        XCTAssertEqual(probe.changes.last, [])
        send(.output("16 8 0 16 8 0 16 8 0\n16 8 0 16 8 0 16 8 0\n"))
        XCTAssertEqual(probe.changes.last, [])

        sut.setDiskActivitySuspended(false)
        send(.output("16 8 0 16 8 0 16 8 0\n"))
        XCTAssertEqual(probe.changes.last, [])
        sut.setDiskActivitySuspended(false)
        send(.output("16 8 0 16 8 0 16 8 0\n16 0 0 16 8 0 16 0 0\n"))
        XCTAssertEqual(probe.changes.last, [])
        send(.output("16 0 0 16 8 0 16 0 0\n"))
        XCTAssertEqual(sut.activeDisks, ["disk5"])
    }
}
