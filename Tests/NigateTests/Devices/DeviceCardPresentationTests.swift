import Combine
import XCTest
@testable import Nigate

@MainActor
final class DeviceCardPresentationTests: XCTestCase {
    private func volume(_ disk: String) -> NTFSDevice {
        NTFSDevice(
            disk: disk, devicePath: "/dev/\(disk)", volume: "/Volumes/\(disk)", volumeName: disk,
            volumeUuid: "uuid-\(disk)", isReadOnly: false, options: "local", isMounted: true,
            isUnmounted: false, canFormat: true, capacity: nil
        )
    }

    private func makeModel(_ devices: [NTFSDevice] = []) -> AppModel {
        var settings = AppSettings(language: L10n.language)
        settings.preventSleep = false
        settings.dynamicIslandHints = true
        let model = AppModel(settings: settings, saveSettings: { _ in })
        model.dependencies = DependencyStatus(macfuse: true, ntfs3g: true, macosVersion: true, isProbed: true)
        model.setTab(.settings)
        model.beginDeviceScan(background: true)
        XCTAssertEqual(model.deviceListAppearance, .scanning)
        for device in devices { model.noteDiskArrival(device.parentDisk) }
        model.publishScannedDevices(devices)
        model.endDeviceScan(published: true)
        XCTAssertEqual(model.cardPresentation.revision, 0)
        return model
    }

    func testLiteSkinUnlockIsUnavailableWithVolumes() {
        let model = AppModel(settings: AppSettings(language: L10n.language), hasGuide: false) { _ in }
        model.setTab(.devices)
        model.beginDeviceScan()
        model.publishScannedDevices([volume("disk911s1")])
        model.endDeviceScan(published: true)
        XCTAssertEqual(model.deviceListAppearance, .cards)
        model.unlockLiteSkins()
        XCTAssertFalse(model.hasSkins)
    }

    func testFirstAndLastDiskCrossfadeWithoutBackgroundScanningPage() {
        let disk = volume("disk911s1")
        let model = makeModel()
        model.noteDiskArrival(disk.parentDisk)
        model.beginDeviceScan(background: true)
        model.updateStatus()
        XCTAssertEqual(model.deviceListAppearance, .empty)
        XCTAssertEqual(model.statusText, L10n.t("status.waitingDevices"))
        model.publishScannedDevices([disk])
        model.endDeviceScan(published: true)
        XCTAssertEqual(model.cardPresentation.revision, 1)
        XCTAssertEqual(model.cardPresentation.motion, .crossfade)
        XCTAssertEqual(model.mainCardRevision, 0)
        model.setTab(.devices)
        XCTAssertEqual(model.mainCardRevision, 0)
        model.notePhysicalRemoval(bsdName: disk.parentDisk)
        XCTAssertTrue(model.cardPresentation.cards.isEmpty)
        XCTAssertEqual(model.cardPresentation.revision, 2)
        XCTAssertEqual(model.cardPresentation.motion, .crossfade)
        model.beginDeviceScan(background: true)
        XCTAssertEqual(model.deviceListAppearance, .empty)
        model.endDeviceScan(published: true)
        model.beginDeviceScan()
        XCTAssertEqual(model.deviceListAppearance, .scanning)
        model.endDeviceScan(published: true)
    }

    func testArrivalRequiresWholeDiskAndIsConsumedOnceForAllPartitions() {
        let a = volume("disk911s1"), b = volume("disk912s1"), c = volume("disk912s2")
        let model = makeModel([a])
        model.noteDiskArrival(b.disk)
        model.publishScannedDevices([a])
        XCTAssertEqual(model.cardPresentation.revision, 0)
        model.noteDiskArrival(b.parentDisk)
        model.publishScannedDevices([a, b])
        XCTAssertEqual(model.cardPresentation.motion, .arrival)
        XCTAssertEqual(model.cardPresentation.revision, 1)
        model.noteDiskArrival(c.parentDisk)
        model.publishScannedDevices([a, b, c])
        model.toggleDisk(b.parentDisk)
        XCTAssertEqual(model.cardPresentation.cards.map(\.parentDisk), [a.parentDisk, b.parentDisk])
        XCTAssertEqual(model.cardPresentation.revision, 1)
        guard case .disk(let group) = model.cardPresentation.cards.last else { return XCTFail("Expected group") }
        XCTAssertTrue(group.isCollapsed)
        XCTAssertEqual(group.volumes, [b, c])
    }

    func testRefreshMountRenameCapacityAndReorderAreNotConnections() {
        let a = volume("disk911s1"), b = volume("disk912s1")
        let model = makeModel([a])
        model.publishScannedDevices([a, b])
        model.applyOptimisticDeviceState(.unmount, a)
        model.applyOptimisticDeviceState(.mount, a)
        model.applyOptimisticDeviceState(.restore, a)
        model.applyOptimisticDeviceState(.rename, a, renamedTo: "Data")
        model.devices[0].capacity = Capacity(total: 100, used: 40, available: 60)
        XCTAssertTrue(model.moveDeviceCard(a.devicePath, to: b.devicePath))
        XCTAssertEqual(model.cardPresentation.cards.map(\.parentDisk), [b.parentDisk, a.parentDisk])
        XCTAssertEqual(model.cardPresentation.revision, 0)
        XCTAssertTrue(model.cardPresentation.holds.isEmpty)
    }

    func testPartitionsLeaveLiveListImmediatelyAndWholeDiskLeavesDisplayOnce() {
        let a = volume("disk911s1"), b = volume("disk911s2"), other = volume("disk912s1")
        let model = makeModel([a, b, other])
        var results: [DeviceNotice.Result] = []
        let subscription = model.deviceResults.sink { results.append($0) }
        defer { subscription.cancel() }
        model.notePhysicalRemoval(bsdName: b.disk)
        model.notePhysicalRemoval(bsdName: a.disk)
        XCTAssertEqual(model.devices, [other])
        XCTAssertEqual(model.mountedWholeDisks(), [other.parentDisk])
        XCTAssertEqual(DeviceBatch(.eject, devices: model.devices)?.targets, [other])
        XCTAssertEqual(model.deviceCards.map(\.parentDisk), [other.parentDisk])
        XCTAssertNotNil(model.cardPresentation.holds[a.parentDisk])
        guard case .disk(let group) = model.cardPresentation.cards.first else { return XCTFail("Expected group") }
        XCTAssertEqual(group.volumes, [a, b])
        XCTAssertEqual(model.cardPresentation.revision, 0)
        XCTAssertTrue(results.isEmpty)
        model.notePhysicalRemoval(bsdName: a.parentDisk)
        model.notePhysicalRemoval(bsdName: a.parentDisk)
        XCTAssertEqual(model.cardPresentation.cards.map(\.parentDisk), [other.parentDisk])
        XCTAssertEqual(model.cardPresentation.motion, .disconnect)
        XCTAssertEqual(model.cardPresentation.revision, 1)
        XCTAssertTrue(model.cardPresentation.holds.isEmpty)
        XCTAssertEqual(results.map(\.key.phase), [.disconnected(disk: a.parentDisk)])
    }

    func testScanBeforeWholeDiskCallbackKeepsNoninteractiveSnapshot() {
        let disk = volume("disk911s1")
        let model = makeModel([disk])
        model.publishScannedDevices([])
        XCTAssertTrue(model.devices.isEmpty)
        XCTAssertEqual(model.cardPresentation.cards.count, 1)
        XCTAssertNotNil(model.cardPresentation.holds[disk.parentDisk])
        XCTAssertEqual(model.cardPresentation.revision, 0)
        model.notePhysicalRemoval(bsdName: disk.parentDisk)
        XCTAssertEqual(model.cardPresentation.revision, 1)
        XCTAssertEqual(model.cardPresentation.motion, .crossfade)
        XCTAssertTrue(model.cardPresentation.cards.isEmpty)
    }

    func testPartitionOnlyChangeEventuallyUpdatesWithoutDisconnectMotion() async throws {
        let a = volume("disk911s1"), b = volume("disk911s2")
        let model = makeModel([a, b])
        model.notePhysicalRemoval(bsdName: a.disk)
        XCTAssertEqual(model.devices, [b])
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertTrue(model.cardPresentation.holds.isEmpty)
        XCTAssertEqual(model.cardPresentation.cards.map(\.id), [b.devicePath])
        XCTAssertEqual(model.cardPresentation.revision, 0)
    }

    func testEjectWaitsForResultInEitherCallbackOrder() {
        let a = volume("disk911s1"), b = volume("disk912s1")
        for callbackFirst in [true, false] {
            let model = makeModel([a, b])
            let key = model.markBusy(a, for: .eject)
            let progress = model.deviceExecutionChanged(.eject, on: a)
            progress(true)
            if callbackFirst {
                model.notePhysicalRemoval(bsdName: key)
                XCTAssertEqual(model.devices, [b])
                XCTAssertEqual(model.cardPresentation.holds[key], .ejecting)
                XCTAssertTrue(model.isDeviceBusy(a))
                XCTAssertEqual(model.bottomProgress.publishedKind, .eject(names: [a.volumeName]))
                XCTAssertNotNil(model.islandProgress)
            }
            XCTAssertEqual(model.cardPresentation.revision, 0)
            progress(false)
            model.finishEjection(on: key, succeeded: true)
            model.clearBusy(key)
            model.applyOptimisticDeviceState(.eject, a)
            if !callbackFirst { model.notePhysicalRemoval(bsdName: key) }
            XCTAssertEqual(model.cardPresentation.revision, 1)
            XCTAssertEqual(model.cardPresentation.motion, .eject)
            XCTAssertEqual(model.cardPresentation.cards.map(\.parentDisk), [b.parentDisk])
            XCTAssertTrue(model.cardPresentation.holds.isEmpty)
            XCTAssertNil(model.islandProgress)
        }
    }

    func testFailedEjectDoesNotAnimateUnlessDiskActuallyDisconnected() {
        let a = volume("disk911s1"), b = volume("disk912s1")
        for unplugged in [false, true] {
            let model = makeModel([a, b])
            let key = model.markBusy(a, for: .eject)
            if unplugged { model.notePhysicalRemoval(bsdName: key) }
            model.finishEjection(on: key, succeeded: false)
            model.clearBusy(key)
            XCTAssertEqual(model.cardPresentation.revision, unplugged ? 1 : 0)
            XCTAssertEqual(model.cardPresentation.motion, unplugged ? .disconnect : nil)
            XCTAssertEqual(model.cardPresentation.cards.count, unplugged ? 1 : 2)
            XCTAssertTrue(model.cardPresentation.holds.isEmpty)
        }
    }

    func testBatchOnlyRemovesSuccessfulDisksTogether() {
        let a = volume("disk911s1"), b = volume("disk912s1"), c = volume("disk913s1")
        let model = makeModel([a, b, c])
        let batch = UUID()
        for disk in [a, b, c] {
            let key = model.markBusy(disk, for: .eject)
            let success = disk != b
            if disk == a { model.notePhysicalRemoval(bsdName: key) }
            model.finishEjection(on: key, succeeded: success, batch: batch)
            model.clearBusy(key)
            if success {
                model.applyOptimisticDeviceState(.eject, disk)
                model.notePhysicalRemoval(bsdName: key)
                XCTAssertEqual(model.cardPresentation.holds[key], .batch(batch))
            }
            XCTAssertEqual(model.cardPresentation.cards.map(\.parentDisk), [a.parentDisk, b.parentDisk, c.parentDisk])
            XCTAssertEqual(model.cardPresentation.revision, 0)
        }
        XCTAssertEqual(model.devices, [b])
        model.finishEjectBatch(batch)
        XCTAssertTrue(model.cardPresentation.holds.isEmpty)
        XCTAssertEqual(model.cardPresentation.cards.map(\.parentDisk), [b.parentDisk])
        XCTAssertEqual(model.cardPresentation.revision, 1)
        XCTAssertEqual(model.cardPresentation.motion, .eject)
    }

    func testFormattingRebuildDoesNotAnimateOrHoldOldCard() {
        let a = volume("disk911s1"), replacement = volume("disk911s2")
        let model = makeModel([a])
        let key = model.markBusy(a, for: .format)
        let progress = model.deviceExecutionChanged(.format, on: a)
        progress(true)
        model.notePhysicalRemoval(bsdName: a.disk)
        model.notePhysicalRemoval(bsdName: key)
        model.noteDiskArrival(key)
        model.beginDeviceScan(background: true)
        model.publishScannedDevices(model.mergedDeviceScan([replacement]))
        XCTAssertEqual(model.deviceListAppearance, .formatting)
        XCTAssertTrue(model.cardPresentation.cards.isEmpty)
        XCTAssertTrue(model.cardPresentation.holds.isEmpty)
        model.publishScannedDevices(model.mergedDeviceScan([replacement], readingBackFormat: key))
        model.endDeviceScan(published: true)
        progress(false)
        model.clearBusy(key)
        XCTAssertEqual(model.cardPresentation.cards.map(\.id), [replacement.devicePath])
        XCTAssertEqual(model.cardPresentation.revision, 0)
    }

    func testScanStartedBeforeUnplugCannotResurrectOldVolume() async throws {
        let disk = volume("disk911s1"), sibling = volume("disk911s2"), other = volume("disk912s1")
        let model = makeModel([disk, sibling, other])
        let scanned = await model.scanQueue.read(model.devices) { stale in
            model.notePhysicalRemoval(bsdName: disk.parentDisk)
            return stale
        }
        model.publishScannedDevices(try XCTUnwrap(scanned))
        XCTAssertEqual(model.devices, [other])
        XCTAssertNil(model.currentDevice(matching: disk))
        XCTAssertEqual(model.cardPresentation.cards.map(\.parentDisk), [other.parentDisk])
        XCTAssertEqual(model.cardPresentation.revision, 1)
        var replacement = disk
        replacement.volumeUuid = "replacement"
        model.noteDiskArrival(disk.parentDisk)
        let fresh = await model.scanQueue.read(model.devices) { _ in [replacement, other] }
        model.publishScannedDevices(try XCTUnwrap(fresh))
        XCTAssertNil(model.currentDevice(matching: disk))
        XCTAssertEqual(model.currentDevice(matching: replacement), replacement)
        XCTAssertEqual(model.devices, [replacement, other])
        XCTAssertEqual(model.cardPresentation.motion, .arrival)
        XCTAssertEqual(model.cardPresentation.revision, 2)
    }

    func testEjectProgressOnlyPreservesTheInFlightDisk() {
        let a = volume("disk911s1"), b = volume("disk912s1"), c = volume("disk913s1")
        let model = makeModel([a, b, c])
        let key = model.markBusy(a, for: .eject)
        let progress = model.deviceExecutionChanged(.eject, on: a, remaining: [b, c])
        progress(true)
        model.publishScannedDevices([c])
        model.publishBottomProgress()
        XCTAssertEqual(model.bottomProgress.publishedKind, .eject(names: [a.volumeName, c.volumeName]))
        progress(false)
        XCTAssertNil(model.bottomProgress.publishedKind)
        model.finishEjection(on: key, succeeded: true)
        model.clearBusy(key)
        model.applyOptimisticDeviceState(.eject, a)
    }

    func testUnmatchedArrivalExpiresOrIsCancelledBeforeReuse() {
        let disk = volume("disk911s1")
        let cards = DeviceFleetStatus.cards(in: [disk], collapsed: [])
        var state = DeviceCardPresentation()
        let time = ContinuousClock.now
        state.arrived(disk.parentDisk, now: time)
        state.update(cards, now: time + .seconds(10))
        XCTAssertEqual(state.revision, 0)
        state.update([])
        state.arrived(disk.parentDisk)
        state.cancelArrival(disk.parentDisk)
        state.update(cards)
        XCTAssertEqual(state.revision, 0)
    }
}
