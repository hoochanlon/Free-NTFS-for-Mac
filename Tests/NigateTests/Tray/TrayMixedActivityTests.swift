import XCTest
@testable import Nigate

final class TrayMixedActivityTests: XCTestCase {
    private func volume(_ partition: String, readOnly: Bool = false, mounted: Bool = true) -> NTFSDevice {
        NTFSDevice(
            disk: partition, devicePath: "/dev/\(partition)",
            volume: mounted ? "/Volumes/\(partition)" : "", volumeName: partition,
            volumeUuid: nil, isReadOnly: readOnly, options: "", isMounted: mounted,
            isUnmounted: !mounted, canFormat: false, capacity: nil
        )
    }

    private func activity(_ devices: [NTFSDevice], copying: NTFSDevice? = nil,
                          deleting: NTFSDevice? = nil, disks: Set<String> = []) -> DeviceFleetStatus.ActivitySnapshot {
        var tracker = DiskActivityTracker()
        if let deleting { tracker.note(.deleting, for: deleting.devicePath) }
        return .init(devices, ioDisks: disks, copyingPaths: copying.map { [$0.volume] } ?? [], tracker: tracker)
    }

    private func signal(_ devices: [NTFSDevice], _ snapshot: DeviceFleetStatus.ActivitySnapshot? = nil,
                        enabled: Bool = true, reduceMotion: Bool = false) -> TrayIconSignal {
        TrayIconSignal(devices: devices, activity: snapshot ?? activity(devices),
                       enabled: enabled, reduceMotion: reduceMotion)
    }

    func testUnmountedIsGrayRegardlessOfReadOnlyPlaceholder() {
        let offline = volume("disk6s1", readOnly: true, mounted: false)
        let locked = volume("disk6s2", readOnly: true)
        let writable = volume("disk6s3")
        XCTAssertEqual(signal([]).bands, [])
        XCTAssertEqual(signal([offline]).bands, [.gray])
        XCTAssertEqual(signal([locked]).bands, [.orange])
        XCTAssertEqual(signal([writable]).bands, [.white])
        XCTAssertTrue(signal([writable]).pulsing.isEmpty)
        let idle = signal([offline, locked, writable])
        XCTAssertEqual(idle.bands, [.green, .orange, .gray])
        XCTAssertTrue(idle.pulsing.isEmpty)
    }

    func testTransferMovesBetweenBandsEvenWhenCountsStayEqual() {
        let locked = volume("disk6s1", readOnly: true)
        let writable = volume("disk6s2")
        let devices = [locked, writable, volume("disk6s3", mounted: false)]
        let first = activity(devices, copying: locked, disks: ["disk6"])
        let second = activity(devices, copying: writable, disks: ["disk6"])
        XCTAssertEqual(first.counts, second.counts)
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(signal(devices, first).pulsing, [.orange])
        XCTAssertEqual(signal(devices, second).pulsing, [.green])
        XCTAssertFalse(signal(devices, second).pulsesFromWhite)
        let wholeDisk = activity(devices, disks: ["disk6"])
        XCTAssertEqual(signal(devices, wholeDisk).pulsing, [.green, .orange])
        XCTAssertEqual(signal(devices, wholeDisk).bands, [.green, .orange, .gray])
        XCTAssertEqual(signal([], wholeDisk), signal([]))
    }

    func testDeletionAndMixedActivityRestoreMountColorsWhenIdle() {
        let source = volume("disk6s1", readOnly: true)
        let target = volume("disk6s2")
        let devices = [source, target]
        let deletion = signal(devices, activity(devices, deleting: target))
        XCTAssertEqual(deletion.bands, [.red])
        XCTAssertEqual(deletion.pulsing, [.red])
        XCTAssertTrue(deletion.pulsesFromWhite)
        XCTAssertEqual(deletion.color(for: .red, shade: false), .white)
        XCTAssertEqual(deletion.color(for: .red, shade: true), .systemRed)
        let mixed = activity(devices, copying: source, deleting: target)
        let active = signal(devices, mixed)
        XCTAssertEqual(active.bands, [.green, .red])
        XCTAssertEqual(active.pulsing, [.green, .red])
        XCTAssertTrue(active.pulsesFromWhite)
        XCTAssertEqual(active.color(for: .green, shade: false), .white)
        XCTAssertEqual(active.color(for: .green, shade: true), .systemGreen)
        let still = signal(devices, mixed, reduceMotion: true)
        XCTAssertEqual(still.bands, active.bands)
        XCTAssertTrue(still.pulsing.isEmpty)
        XCTAssertFalse(still.pulsesFromWhite)
        XCTAssertEqual(signal(devices).bands, [.green, .orange])
        XCTAssertTrue(signal(devices).pulsing.isEmpty)
    }

    func testAllReadWritePulsesWhiteToGreen() {
        let writable = volume("disk6s1")
        let idle = signal([writable])
        XCTAssertEqual(idle.bands, [.white])
        XCTAssertFalse(idle.pulsesFromWhite)
        let busy = signal([writable], activity([writable], copying: writable))
        XCTAssertEqual(busy.bands, [.green])
        XCTAssertEqual(busy.pulsing, [.green])
        XCTAssertTrue(busy.pulsesFromWhite)
        XCTAssertEqual(busy.color(for: .green, shade: false), .white)
        XCTAssertEqual(busy.color(for: .green, shade: true), .systemGreen)
        let still = signal([writable], activity([writable], copying: writable), reduceMotion: true)
        XCTAssertEqual(still.bands, [.green])
        XCTAssertTrue(still.pulsing.isEmpty)
    }

    @MainActor
    func testSwitchOnlyAffectsMenuBarSignal() async {
        let model = AppModel()
        let device = volume("disk6s1")
        model.devices = [device]
        let snapshot = activity(model.devices, copying: device)
        model.settings.trayActivityPulse = false
        model.publishActivity(snapshot)
        func current() -> TrayIconSignal {
            signal(model.devices, model.activitySnapshot, enabled: model.settings.trayActivityPulse)
        }
        XCTAssertEqual(current().bands, [])
        XCTAssertTrue(current().pulsing.isEmpty)
        XCTAssertEqual(model.fleetActivity.generalActivity, 1)
        XCTAssertNotEqual(model.activitySnapshot.kind(for: device), .idle)
        model.settings.trayActivityPulse = true
        XCTAssertEqual(current().bands, [.green])
        XCTAssertEqual(current().pulsing, [.green])
    }
}
