import Combine
import XCTest
@testable import Nigate

@MainActor
final class PhysicalRemovalNoticeTests: XCTestCase {
    private let backup = noticeDevice("disk901s1", name: "备份盘")
    private let data = noticeDevice("disk901s2", name: "资料")
    private let other = noticeDevice("disk902s1", name: "备份盘")

    private func notices(
        for devices: [NTFSDevice], simulate: (AppModel) -> Void
    ) -> [DeviceNotice.Result] {
        let language = L10n.language
        defer { L10n.apply(language) }
        var settings = AppSettings(language: .zhCN)
        settings.preventSleep = false
        let model = AppModel(settings: settings, saveSettings: { _ in })
        model.devices = devices
        model.rememberNTFSDevices(devices)
        var results: [DeviceNotice.Result] = []
        let subscription = model.deviceResults.sink { results.append($0) }
        defer { subscription.cancel() }
        simulate(model)
        return results
    }

    func testWholeDiskRemovalNamesDeviceAndIgnoresRepeatedEvents() {
        let results = notices(for: [backup, other]) { model in
            model.notePhysicalRemoval(bsdName: "disk999")
            model.notePhysicalRemoval(bsdName: "disk901")
            model.notePhysicalRemoval(bsdName: backup.disk)
            model.notePhysicalRemoval(bsdName: "disk901")
            XCTAssertEqual(model.devices, [other])
            model.notePhysicalRemoval(bsdName: "disk902")

            var tray = model.trayDisconnects
            XCTAssertEqual(tray.current?.text, "设备“备份盘 (disk901s1)”已断开连接")
            guard let first = tray.deadline else { return XCTFail("托盘提示应自动消失") }
            tray.advance(at: first)
            XCTAssertEqual(tray.current?.text, "设备“备份盘”已断开连接")
            guard let second = tray.deadline else { return XCTFail("第二条提示也应有阅读时间") }
            tray.advance(at: second)
            XCTAssertNil(tray.current)
        }
        XCTAssertEqual(results.map(\.text), ["设备“备份盘 (disk901s1)”已断开连接", "设备“备份盘”已断开连接"])
        XCTAssertEqual(results.first?.key.phase, .disconnected(disk: "disk901"))
    }

    func testPartitionsBeforeWholeDiskProduceOneOrderedNotice() {
        let results = notices(for: [backup, data]) { model in
            model.notePhysicalRemoval(bsdName: data.disk)
            model.notePhysicalRemoval(bsdName: backup.disk)
            XCTAssertTrue(model.devices.isEmpty)
            XCTAssertTrue(model.transitions.knownDevices.isEmpty)
            model.notePhysicalRemoval(bsdName: "disk901")
        }
        XCTAssertEqual(results.map(\.text), ["设备“disk901 › 备份盘、资料”已断开连接"])
        XCTAssertEqual(results.first?.key.identities, [backup.identity, data.identity])
    }

    func testScanCanFinishBeforeWholeDiskCallback() {
        let results = notices(for: [backup]) { model in
            model.devices = []
            model.rememberNTFSDevices([])
            model.notePhysicalRemoval(bsdName: "disk901")
        }
        XCTAssertEqual(results.map(\.text), ["设备“备份盘”已断开连接"])
    }

    func testUnmountAndPartitionOnlyDisappearanceAreSilent() {
        XCTAssertTrue(notices(for: [backup, data]) { model in
            model.applyOptimisticDeviceState(.unmount, backup)
            model.notePhysicalRemoval(bsdName: data.disk)
            XCTAssertEqual(model.devices.map(\.disk), [backup.disk])
        }.isEmpty)
    }

    func testEjectSuppressesWholeDiskNoticeInEitherOrder() {
        for callbackFirst in [true, false] {
            let results = notices(for: [backup, data]) { model in
                let key = model.markBusy(backup, for: .eject)
                model.notePhysicalRemoval(bsdName: backup.disk)
                if callbackFirst { model.notePhysicalRemoval(bsdName: "disk901") }
                model.finishEjection(on: key, succeeded: true)
                model.clearBusy(key)
                model.applyOptimisticDeviceState(.eject, backup)
                if !callbackFirst { model.notePhysicalRemoval(bsdName: "disk901") }
                XCTAssertTrue(model.devices.isEmpty)
                XCTAssertNil(model.trayDisconnects.current)
            }
            XCTAssertTrue(results.isEmpty)
        }
    }

    func testUnnamedWholeDiskFallsBackToDiskNumber() {
        let disk = noticeDevice("disk903", name: "  ")
        let results = notices(for: [disk]) { model in
            model.notePhysicalRemoval(bsdName: disk.disk)
        }
        XCTAssertEqual(results.map(\.text), ["设备“disk903”已断开连接"])
    }

    func testEjectDoesNotHideAnotherDisksDisconnect() {
        let results = notices(for: [data, other]) { model in
            let key = model.markBusy(data, for: .eject)
            model.notePhysicalRemoval(bsdName: other.parentDisk)
            model.finishEjection(on: key, succeeded: true)
            model.clearBusy(key)
            model.applyOptimisticDeviceState(.eject, data)
            model.notePhysicalRemoval(bsdName: data.parentDisk)
        }
        XCTAssertEqual(results.map(\.text), ["设备“备份盘”已断开连接"])
    }

    func testFailedEjectPreservesActualDisconnect() {
        let results = notices(for: [backup]) { model in
            let key = model.markBusy(backup, for: .eject)
            model.notePhysicalRemoval(bsdName: "disk901")
            XCTAssertNil(model.trayDisconnects.current)
            model.finishEjection(on: key, succeeded: false)
            XCTAssertEqual(model.trayDisconnects.current?.text, "设备“备份盘”已断开连接")
            model.clearBusy(key)
        }
        XCTAssertEqual(results.map(\.text), ["设备“备份盘”已断开连接"])
    }

    func testDisconnectRespectsIslandToggleAndQuitPhase() {
        XCTAssertTrue(notices(for: [backup, other]) { model in
            model.settings.dynamicIslandHints = false
            model.notePhysicalRemoval(bsdName: "disk901")
            XCTAssertEqual(model.trayDisconnects.current?.text, "设备“备份盘 (disk901s1)”已断开连接")
            model.settings.dynamicIslandHints = true
            model.setQuitPhase(.confirming)
            model.notePhysicalRemoval(bsdName: "disk902")
            XCTAssertTrue(model.devices.isEmpty)
            var tray = model.trayDisconnects
            tray.advance(at: .now + .seconds(10))
            XCTAssertNil(tray.current)
        }.isEmpty)
    }

    func testStalePartitionNameExpiresBeforeDiskNumberIsReused() {
        let transitions = DeviceTransitions()
        let now = ContinuousClock.now
        XCTAssertTrue(transitions.disconnectedVolumes(bsdName: data.disk, removed: [data], at: now).isEmpty)
        XCTAssertEqual(transitions.disconnectedVolumes(bsdName: "disk901", removed: [backup],
                                                        at: now + .seconds(5)), [backup])
    }
}
