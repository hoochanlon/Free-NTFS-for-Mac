import AppKit
import Combine
import SwiftUI
import XCTest
@testable import Nigate

private func noticeDevice(_ disk: String, name: String) -> NTFSDevice {
    NTFSDevice(
        disk: disk, devicePath: "/dev/\(disk)", volume: "/Volumes/\(name)", volumeName: name,
        volumeUuid: nil, isReadOnly: false, options: "local", isMounted: true, isUnmounted: false,
        canFormat: true, capacity: nil
    )
}

final class IslandNoticeQueueTests: XCTestCase {
    func testOnlyErrorNoticesUseRedIcons() {
        let disk = noticeDevice("disk901s1", name: "Backup")
        let eject = DeviceNotice(.eject, on: disk, devices: [disk])
        let disconnected = eject.key(.disconnected(disk: disk.parentDisk))
        func color(_ key: DeviceNotice.Key?) -> Color {
            IslandNoticeQueue.Message(text: "Backup", isProgress: false, deviceKey: key).iconTint
        }
        XCTAssertEqual(color(disconnected), .mint)
        XCTAssertEqual(color(eject.key(.success(renamedTo: nil))), .mint)
        XCTAssertEqual(color(eject.key(.cancelled)), .mint)
        XCTAssertEqual(color(nil), .mint)
    }

    func testQueuedErrorsKeepTheirTintWithoutAffectingLaterNotices() throws {
        var queue = IslandNoticeQueue()
        let start = ContinuousClock.now
        queue.enqueueUpdateCheck(.init(text: "检查更新"), at: start)
        queue.enqueueUpdateCheck(.init(text: "检查失败", isError: true), at: start)
        queue.update(.init(enabled: true, progress: nil, toast: .init(text: "刷新失败", isError: true)), at: start)
        queue.update(.init(enabled: true, progress: nil, toast: .init(text: "已完成")), at: start)
        XCTAssertEqual(queue.current?.iconTint, .mint)
        for expected in [Color.red, .red, .mint] {
            let deadline = try XCTUnwrap(queue.deadline)
            queue.advance(at: deadline)
            XCTAssertEqual(queue.current?.iconTint, expected)
        }
    }

    func testReadingTimeGrowsWithTextWidthAndCountsBothLines() {
        let short = IslandNoticeQueue.Message(text: "已取消「重命名」", isProgress: false)
        let title = "正在将 4 个卷从只读转为读写："
        let names = "Untitled、Untitled 1、SanDisk、toshiba"
        let single = IslandNoticeQueue.Message(text: title, isProgress: false)
        let multi = IslandNoticeQueue.Message(text: title + "\n" + names, isProgress: false)
        let long = String(repeating: "External Storage、", count: 10)

        XCTAssertEqual(short.minimumDuration, .seconds(2))
        XCTAssertGreaterThan(single.minimumDuration, short.minimumDuration)
        XCTAssertGreaterThan(multi.minimumDuration, single.minimumDuration)
        XCTAssertGreaterThan(multi.minimumDuration,
                             IslandNoticeQueue.Message(text: names, isProgress: false).minimumDuration)
        XCTAssertLessThan(multi.minimumDuration, .seconds(6))
        XCTAssertEqual(IslandNoticeQueue.Message(text: long, isProgress: false).minimumDuration, .seconds(6))
        XCTAssertEqual(IslandNoticeQueue.Message(text: long, isProgress: true).minimumDuration, .seconds(4))
    }

    private func batch(_ action: DeviceAction, title: String, count: Int = 2) -> DeviceNotice {
        let targets = ["A", "B", "C"].prefix(count).enumerated().map {
            noticeDevice("disk\($0.offset + 4)s1", name: $0.element)
        }
        return DeviceNotice(batch: action, title: title, targets: targets)
    }

    func testBatchStaysVisibleAcrossVolumesAndRefreshGaps() throws {
        for (action, title) in [(DeviceAction.restore, "全只读"), (.mount, "全读写"), (.unmount, "全卸载"), (.eject, "全推出")] {
            var queue = IslandNoticeQueue()
            let notice = batch(action, title: title)
            let start = ContinuousClock.now
            let progress = IslandNoticeQueue.Message(text: notice.progress, isProgress: true, isBatch: true,
                                                     deviceKey: notice.key(.progress))
            func input(_ volume: String?) -> IslandNoticeQueue.Input {
                .init(enabled: true, progress: volume, toast: nil,
                      batchProgress: notice.progress, progressKey: notice.key(.progress))
            }
            queue.update(input("A"), at: start)
            let ready = start + progress.minimumDuration
            XCTAssertEqual(queue.deadline, ready)
            queue.advance(at: ready)
            XCTAssertEqual(queue.current, progress)
            XCTAssertNil(queue.deadline)
            queue.update(input(nil), at: start + .seconds(5))
            XCTAssertNil(queue.deadline)
            XCTAssertEqual(queue.current, progress)
            queue.update(input("B"), at: start + .seconds(7))
            XCTAssertEqual(queue.current, progress)
            let end = start + .seconds(8)
            let result = notice.summary(succeeded: 2, cancelled: 0)
            queue.enqueueDeviceResult(result, at: end)
            queue.update(.init(enabled: true, progress: nil, toast: nil), at: end)
            let names = notice.names.joined(separator: L10n.t("messages.nameListSeparator"))
            let message = try XCTUnwrap(queue.current)
            XCTAssertEqual(message, .init(text: "\(title) · ✓ 2/2\n\(names)", isProgress: false, isBatch: true,
                                          deviceKey: result.key))
            XCTAssertEqual(queue.deadline, end + message.minimumDuration)
            queue.advance(at: end + message.minimumDuration)
            XCTAssertNil(queue.current)
        }
    }

    func testFastBatchShowsOnePartialResultAfterMinimumProgressTime() throws {
        let notice = batch(.unmount, title: "全卸载", count: 3)
        let start = ContinuousClock.now
        var queue = IslandNoticeQueue()
        queue.update(.init(enabled: true, progress: nil, toast: nil, batchProgress: notice.progress), at: start)
        let ready = try XCTUnwrap(queue.deadline)
        let result = notice.summary(succeeded: 1, cancelled: 1)
        queue.enqueueDeviceResult(result, at: start + .seconds(1))
        queue.update(.init(enabled: true, progress: nil, toast: nil), at: start + .seconds(1))
        XCTAssertEqual(queue.current?.text, notice.progress)
        queue.advance(at: ready)
        let names = notice.names.joined(separator: L10n.t("messages.nameListSeparator"))
        let message = try XCTUnwrap(queue.current)
        XCTAssertEqual(message.text, "全卸载 · ⚠︎ 1/3\n\(names)")
        XCTAssertEqual(message.deviceKey, notice.key(.summary(succeeded: 1, cancelled: 1, hasFailure: true)))
        XCTAssertEqual(message.iconTint, .red)
        XCTAssertEqual(queue.deadline, ready + message.minimumDuration)
        queue.advance(at: ready + message.minimumDuration)
        XCTAssertNil(queue.current)
    }

    func testOnlyFailedBatchItemsTurnTheIconRed() {
        let notice = batch(.mount, title: "全读写")
        func tint(_ result: DeviceNotice.Result) -> Color? {
            var queue = IslandNoticeQueue()
            queue.enqueueDeviceResult(result)
            return queue.current?.iconTint
        }
        XCTAssertEqual(tint(notice.summary(succeeded: 2, cancelled: 0)), .mint)
        XCTAssertEqual(tint(notice.summary(succeeded: 1, cancelled: 1)), .mint)
        XCTAssertEqual(tint(notice.summary(succeeded: 1, cancelled: 0, skipped: 1)), .mint)
        XCTAssertEqual(tint(notice.summary(succeeded: 1, cancelled: 0)), .red)
    }

    func testCancelledBatchDoesNotReportSuccess() {
        let notice = batch(.mount, title: "全读写")
        let result = notice.summary(succeeded: 0, cancelled: 2)
        XCTAssertEqual(result, notice.cancellation)
        XCTAssertEqual(result.key, notice.key(.cancelled))
        let names = notice.names.joined(separator: L10n.t("messages.nameListSeparator"))
        XCTAssertEqual(result.text, L10n.t("messages.cancelled", ["action": notice.title]) + "\n" + names)
    }

    func testInterleavedKeysExpireIndependentlyWithoutExtendingWindow() {
        let a = DeviceNotice.Key(action: .mount, identities: ["A"], phase: .progress)
        let b = DeviceNotice.Key(action: .mount, identities: ["B"], phase: .progress)
        let start = ContinuousClock.now
        var window = DeviceNoticeWindow()
        XCTAssertTrue(window.admit(a, at: start))
        XCTAssertTrue(window.admit(b, at: start + .seconds(5)))
        XCTAssertFalse(window.admit(a, at: start + .milliseconds(14_999)))
        XCTAssertTrue(window.admit(a, at: start + .seconds(15)))
        XCTAssertFalse(window.admit(b, at: start + .seconds(15)))
        XCTAssertFalse(window.admit(a, at: start + .seconds(20)))
        XCTAssertNil(window.deadlines[b])
        XCTAssertEqual(window.deadlines[a], start + .seconds(30))
    }

    @MainActor
    func testSameTurnEqualTextResultsSurviveBothCurrentAndPendingQueue() throws {
        let original = L10n.language
        defer { L10n.apply(original) }
        let model = AppModel(settings: AppSettings(language: .en), saveSettings: { _ in })
        let start = ContinuousClock.now
        var queue = IslandNoticeQueue()
        let subscription = model.deviceResults.sink { queue.enqueueDeviceResult($0, at: start) }
        defer { subscription.cancel() }
        let results = ["A", "B", "C"].map { identity in
            DeviceNotice.Result(text: "Done", key: .init(action: .mount, identities: [identity],
                                                       phase: .success(renamedTo: nil)), isBatch: false)
        }
        model.publishDeviceResult(results[0])
        model.publishDeviceResult(results[1])
        model.publishDeviceResult(.init(text: "changed", key: results[0].key, isBatch: false))
        model.publishDeviceResult(results[2])
        for result in results {
            XCTAssertEqual(queue.current?.text, result.text)
            XCTAssertEqual(queue.current?.deviceKey, result.key)
            let deadline = try XCTUnwrap(queue.deadline)
            queue.advance(at: deadline - .milliseconds(1))
            XCTAssertEqual(queue.current?.deviceKey, result.key)
            queue.advance(at: deadline)
        }
        XCTAssertNil(queue.current)
        XCTAssertNil(queue.deadline)
    }

    func testRapidProgressChangesKeepFirstThenShowOnlyLatest() {
        var queue = IslandNoticeQueue()
        let start = ContinuousClock.now
        queue.update(.init(enabled: true, progress: "A", toast: nil), at: start)
        queue.update(.init(enabled: true, progress: "B", toast: nil), at: start + .milliseconds(100))
        queue.update(.init(enabled: true, progress: "C", toast: nil), at: start + .milliseconds(1900))
        XCTAssertEqual(queue.current, .init(text: "A", isProgress: true))
        XCTAssertEqual(queue.deadline, start + .seconds(2))

        queue.advance(at: start + .seconds(2))
        XCTAssertEqual(queue.current, .init(text: "C", isProgress: true))
        queue.advance(at: start + .seconds(4))
        XCTAssertEqual(queue.current?.text, "C")
        XCTAssertNil(queue.deadline)
    }

    func testQueuedResultsGetFullReadingTimeAfterProgress() {
        var queue = IslandNoticeQueue()
        let start = ContinuousClock.now
        queue.update(.init(enabled: true, progress: "挂载中", toast: nil), at: start)
        queue.update(.init(enabled: true, progress: nil, toast: .init(text: "完成 A")), at: start + .milliseconds(200))
        let second = IslandNoticeQueue.Message(text: "已卸载以下卷：Untitled、Untitled 1、SanDisk、toshiba", isProgress: false)
        let input = IslandNoticeQueue.Input(enabled: true, progress: nil, toast: .init(text: second.text))
        queue.update(input, at: start + .milliseconds(400))
        queue.update(input, at: start + .milliseconds(600))
        XCTAssertEqual(queue.current, .init(text: "挂载中", isProgress: true))

        let first = start + .seconds(2)
        queue.advance(at: first)
        XCTAssertEqual(queue.current, .init(text: "完成 A", isProgress: false))
        let next = first + .seconds(2)
        queue.advance(at: next - .milliseconds(1))
        XCTAssertEqual(queue.current?.text, "完成 A")
        queue.advance(at: next)
        XCTAssertEqual(queue.current, second)
        XCTAssertGreaterThan(second.minimumDuration, .seconds(2))
        XCTAssertEqual(queue.deadline, next + second.minimumDuration)
        queue.advance(at: next + second.minimumDuration)
        XCTAssertNil(queue.current)
        XCTAssertNil(queue.deadline)
    }

    func testBriefProgressGapDoesNotCollapseOrRestartSameMessage() {
        var queue = IslandNoticeQueue()
        let start = ContinuousClock.now
        queue.update(.init(enabled: true, progress: "A", toast: nil), at: start)
        let end = start + .seconds(5)
        queue.update(.init(enabled: true, progress: nil, toast: nil), at: end)
        XCTAssertEqual(queue.current?.text, "A")
        queue.update(.init(enabled: true, progress: "A", toast: nil), at: end + .milliseconds(100))
        queue.advance(at: end + .milliseconds(300))
        XCTAssertEqual(queue.current?.text, "A")
        XCTAssertNil(queue.deadline)
        queue.update(.init(enabled: true, progress: nil, toast: nil), at: end + .seconds(1))
        queue.advance(at: end + .milliseconds(1300))
        XCTAssertNil(queue.current)
    }

    func testDisablingClearsCurrentAndPendingNoticesImmediately() {
        var queue = IslandNoticeQueue()
        let start = ContinuousClock.now
        queue.update(.init(enabled: true, progress: nil, toast: .init(text: "A")), at: start)
        queue.update(.init(enabled: true, progress: "B", toast: .init(text: "C")), at: start + .seconds(1))
        XCTAssertEqual(queue.current, .init(text: "A", isProgress: false))
        queue.update(.init(enabled: false, progress: "B", toast: .init(text: "D")), at: start + .seconds(2))
        XCTAssertNil(queue.current)
        XCTAssertNil(queue.deadline)
        queue.update(.init(enabled: true, progress: "B", toast: nil), at: start + .seconds(3))
        XCTAssertEqual(queue.current, .init(text: "B", isProgress: true))
        queue.update(.init(enabled: true, progress: nil, toast: nil), at: start + .seconds(4))
        queue.advance(at: start + .seconds(5))
        XCTAssertNil(queue.current)
    }
}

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

@MainActor
final class DeviceNoticeProgressTests: XCTestCase {
    private let a = noticeDevice("disk4s1", name: "Backup")
    private let b = noticeDevice("disk5s1", name: "Backup")

    private func makeModel() -> AppModel {
        let model = AppModel(settings: AppSettings(language: L10n.language), saveSettings: { _ in })
        model.devices = [a, b]
        return model
    }

    func testIslandOmitsParentDiskForSingleVolume() {
        let model = makeModel()
        var target = noticeDevice("disk4s2", name: "toshiba")
        target.diskLayout = WholeDiskLayout(disk: "disk4", partitions: [.ntfs(target)])
        model.devices = [target]
        let progress = model.executionProgress(.restore, on: target)
        progress(true)
        XCTAssertEqual(model.islandProgress?.text, L10n.t("messages.restoringReadOnly", ["name": "toshiba"]))
        progress(false)
    }

    func testNoticeKeepsParentDiskForMixedAndPartiallySelectedMultiVolumeDisks() {
        var target = noticeDevice("disk4s2", name: "toshiba")
        let other = DiskDataPartition(disk: "disk4s3", name: "Data", filesystem: "exFAT", isNTFS: false, isMounted: false)
        target.diskLayout = WholeDiskLayout(disk: "disk4", partitions: [.ntfs(target), other])
        XCTAssertEqual(target.noticeName(in: [target]), "disk4 › toshiba")

        let sibling = noticeDevice("disk4s3", name: "Data")
        target.diskLayout = WholeDiskLayout(disk: "disk4", partitions: [.ntfs(target), .ntfs(sibling)])
        let batch = DeviceNotice(batch: .restore, title: "Restore", targets: [target])
        XCTAssertEqual(batch.names, ["disk4 › toshiba"])
    }

    func testIslandShowsParentDiskAndVolumeForBothMountTransitions() {
        let model = makeModel()
        var target = noticeDevice("disk4s3", name: "Untitled")
        let sibling = noticeDevice("disk4s2", name: "Untitled 1")
        for (action, key) in [(DeviceAction.restore, "messages.restoringReadOnly"), (.mount, "messages.remountingReadWrite")] {
            target.isReadOnly = action == .mount
            model.devices = [target, sibling]
            let progress = model.executionProgress(action, on: target)
            progress(true)
            XCTAssertEqual(model.islandProgress?.text, L10n.t(key, ["name": "disk4 › Untitled"]))
            XCTAssertEqual(model.progressHint, L10n.t(key, ["name": "Untitled"]))
            progress(false)
        }
    }

    func testBatchDistinguishesSameNamedPartitionsOnOneDisk() {
        let targets = [noticeDevice("disk4s2", name: "Backup"), noticeDevice("disk4s3", name: "Backup")]
        let batch = DeviceNotice(batch: .restore, title: "Restore", targets: targets)
        XCTAssertEqual(batch.names, ["disk4 › Backup (disk4s2)", "disk4 › Backup (disk4s3)"])
    }

    func testProgressDecidedOncePerExecutionAcrossRefreshAndReauthorization() throws {
        let model = makeModel()
        let first = model.executionProgress(.format, on: a)
        first(false)
        XCTAssertTrue(model.deviceNoticeWindow.deadlines.isEmpty)
        first(true)
        let shown = try XCTUnwrap(model.islandProgress)
        XCTAssertEqual(shown.text, L10n.t("messages.formattingIsland", ["names": "Backup (disk4s1)"]))
        XCTAssertEqual(model.progressHint, L10n.t("messages.formattingHint", ["name": "Backup"]))
        XCTAssertEqual(shown.key, DeviceNotice(.format, on: a, devices: model.devices).key(.progress))
        first(true)
        model.publishBottomProgress()
        XCTAssertEqual(model.islandProgress, shown)
        first(false)
        XCTAssertNil(model.islandProgress)
        first(true)
        XCTAssertEqual(model.islandProgress, shown)
        first(false)

        let other = model.executionProgress(.format, on: b)
        other(true)
        XCTAssertEqual(try XCTUnwrap(model.islandProgress).text, L10n.t("messages.formattingIsland", ["names": "Backup (disk5s1)"]))
        other(false)
        let repeatA = model.executionProgress(.format, on: a)
        repeatA(true)
        XCTAssertNil(model.islandProgress)
        XCTAssertNotNil(model.progressHint)
        XCTAssertEqual(model.operationRing.actions, [.format])
        XCTAssertTrue(model.bottomProgress.isFormatting(parentDisk: a.parentDisk))
        repeatA(false)
        // 模拟时间窗已清空，再次授权也不能让已隐藏的执行突然上屏。
        model.deviceNoticeWindow = DeviceNoticeWindow()
        repeatA(true)
        model.publishBottomProgress()
        XCTAssertNil(model.islandProgress)
        XCTAssertTrue(model.deviceNoticeWindow.deadlines.isEmpty)
        repeatA(false)
        XCTAssertNil(model.progressHint)
        XCTAssertTrue(model.operationRing.actions.isEmpty)
    }

    func testHiddenOwnerDoesNotHideConcurrentDeviceOrResurrectAfterCleanup() throws {
        let model = makeModel()
        let first = model.executionProgress(.restore, on: a)
        let duplicate = model.executionProgress(.restore, on: a)
        let second = model.executionProgress(.restore, on: b)
        first(true)
        duplicate(true)
        second(true)
        let both = try XCTUnwrap(model.islandProgress)
        XCTAssertTrue(both.text.contains(a.disk))
        XCTAssertTrue(both.text.contains(b.disk))
        first(false)
        let remaining = try XCTUnwrap(model.islandProgress)
        XCTAssertFalse(remaining.text.contains(a.disk))
        XCTAssertTrue(remaining.text.contains(b.disk))
        XCTAssertEqual(model.bottomProgress.publishedKind, .restoreReadOnly(names: ["Backup", "Backup"]))
        var restored = b
        restored.isReadOnly = true
        model.devices = [a, restored]
        model.publishBottomProgress()
        XCTAssertNil(model.islandProgress)
        XCTAssertEqual(model.bottomProgress.publishedKind, .restoreReadOnly(names: ["Backup"]))
        second(false)
        duplicate(false)
        XCTAssertNil(model.progressHint)
    }

    func testHiddenHigherPriorityDoesNotMaskOtherAction() {
        let model = makeModel()
        model.beginProgress(.format, for: [a])
        XCTAssertNotNil(model.islandProgress)
        model.endProgress(.format, for: a)
        model.beginProgress(.format, for: [a])
        model.beginProgress(.eject, for: [b])
        XCTAssertEqual(model.islandProgress?.key.action, .eject)
        XCTAssertEqual(model.bottomProgress.publishedKind, .format(names: [a.volumeName]))
        XCTAssertEqual(model.operationRing.actions, [.format, .eject])
        model.endProgress(.eject, for: b)
        XCTAssertNil(model.islandProgress)
        model.endProgress(.format, for: a)
        XCTAssertNil(model.progressHint)
    }

    func testWholeBatchDeduplicatesOnceWithoutReservingIndividualWindows() {
        let model = makeModel()
        for targets in [[a, b], [b, a]] {
            let notice = DeviceNotice(batch: .restore, title: "Restore", targets: targets)
            let batch = AppModel.BatchNotice(id: UUID(), notice: notice)
            let expected = targets.first == a ? notice.progress : nil
            let first = model.executionProgress(.restore, on: targets[0], remaining: targets[1...])
            model.islandBatches.append(batch)
            first(true)
            XCTAssertEqual(model.islandProgress?.text, expected)
            first(false)
            model.publishBottomProgress()
            XCTAssertNil(model.progressHint)
            XCTAssertEqual(model.islandProgress?.text, expected)
            let last = model.executionProgress(.restore, on: targets[1])
            last(true)
            XCTAssertEqual(model.islandProgress?.text, expected)
            XCTAssertNotNil(model.progressHint)
            last(false)
            model.islandBatches.removeAll { $0.id == batch.id }
            XCTAssertNil(model.islandProgress)
        }
        let single = model.executionProgress(.restore, on: b)
        single(true)
        XCTAssertEqual(model.islandProgress?.key.identities, [b.identity])
        single(false)
    }

    func testProgressCancellationSuccessAndBatchEventsAreIndependent() {
        let model = makeModel()
        var received: [DeviceNotice.Result] = []
        let subscription = model.deviceResults.sink { received.append($0) }
        defer { subscription.cancel() }
        let single = DeviceNotice(.restore, on: a, devices: model.devices)
        let batch = DeviceNotice(batch: .restore, title: "Restore", targets: [a, b])
        let success = single.success(.init(key: "messages.restoreSuccess"), on: a)
        model.showToast("existing")
        model.showCancelledAction(single)
        model.publishBatchResult(batch, succeeded: 0, cancelled: 2)
        model.settings.dynamicIslandCancellationHints = true
        model.settings.dynamicIslandHints = false
        model.showCancelledAction(single)
        model.publishBatchResult(batch, succeeded: 2, cancelled: 0)
        XCTAssertTrue(received.isEmpty)
        model.settings.dynamicIslandHints = true
        let execute = model.executionProgress(.restore, on: a)
        execute(true)
        XCTAssertEqual(model.islandProgress?.key, single.key(.progress))
        execute(false)
        model.showCancelledAction(single)
        model.publishDeviceResult(success)
        model.showCancelledAction(single)
        model.publishBatchResult(batch, succeeded: 0, cancelled: 2)
        model.publishBatchResult(batch, succeeded: 2, cancelled: 0)
        XCTAssertEqual(received, [single.cancellation, success, batch.cancellation,
                                  batch.summary(succeeded: 2, cancelled: 0)])
        XCTAssertEqual(model.toast, AppToast(text: "existing"))
    }
}

@MainActor
final class FormatConfirmProgressTests: XCTestCase {
    private func scanModel() -> AppModel {
        var settings = AppSettings(language: .zhCN)
        settings.preventSleep = false
        let model = AppModel(settings: settings, saveSettings: { _ in })
        model.dependencies = DependencyStatus(macfuse: true, ntfs3g: true, macosVersion: true, isProbed: true)
        model.beginDeviceScan()
        model.endDeviceScan(published: true)
        return model
    }

    func testOnlyVolumeKeepsFormattingThroughDisappearanceAndReadback() async {
        let language = L10n.language
        defer { L10n.apply(language) }
        let model = scanModel()
        let old = noticeDevice("disk901s1", name: "toshiba")
        let new = noticeDevice("disk901s2", name: "toshiba")
        model.devices = [old]
        model.rememberNTFSDevices([old])
        let key = model.markBusy(old, for: .format)
        let progress = model.deviceExecutionChanged(.format, on: old)
        progress(true)
        model.beginDeviceScan()
        model.notePhysicalRemoval(bsdName: old.disk)
        XCTAssertTrue(model.devices.isEmpty)
        XCTAssertTrue(model.deviceCards.isEmpty)
        XCTAssertTrue(model.isDeviceBusy(old))
        XCTAssertEqual(model.deviceListAppearance, .formatting)
        XCTAssertEqual(model.statusText, "正在格式化磁盘")
        XCTAssertTrue(model.progressHint?.contains("toshiba") == true)
        XCTAssertTrue(model.mergedDeviceScan([old]).isEmpty)
        XCTAssertTrue(model.mergedDeviceScan([new]).isEmpty)
        model.endDeviceScan(published: true)
        model.applyOptimisticDeviceState(.format, old)
        XCTAssertEqual(model.deviceListAppearance, .formatting)

        var scans = 0
        var finished = false
        await model.refreshDevicesAfterAction(.format, device: old, scan: { known in
            XCTAssertTrue(known.isEmpty)
            XCTAssertTrue(model.isScanningDevices)
            XCTAssertEqual(model.deviceListAppearance, .formatting)
            XCTAssertEqual(model.statusText, "正在格式化磁盘")
            XCTAssertFalse(finished)
            scans += 1
            return scans == 1 ? [] : [new]
        }) {
            XCTAssertEqual(model.devices, [new])
            XCTAssertFalse(model.isScanningDevices)
            progress(false)
            model.clearBusy(key)
            finished = true
        }
        XCTAssertTrue(finished)
        XCTAssertEqual(scans, 2)
        XCTAssertNil(model.progressHint)
        XCTAssertFalse(model.isDeviceBusy(new))
        XCTAssertEqual(model.deviceListAppearance, .cards)
        XCTAssertNotEqual(model.statusText, "正在格式化磁盘")
    }

    func testFormatDoesNotMaskOtherDisksOrRetainOldPartitions() {
        let language = L10n.language
        defer { L10n.apply(language) }
        let model = scanModel()
        let target = noticeDevice("disk901s1", name: "Data")
        let sibling = noticeDevice("disk901s2", name: "Backup")
        let other = noticeDevice("disk902s1", name: "Other")
        model.devices = [target, sibling, other]
        model.rememberNTFSDevices(model.devices)
        model.beginProgress(.format, for: [target])
        XCTAssertEqual(model.mergedDeviceScan(model.devices), [other])
        model.applyOptimisticDeviceState(.format, target)
        XCTAssertEqual(model.devices, [other])
        XCTAssertEqual(model.transitions.knownDevices, [other])
        XCTAssertEqual(model.deviceListAppearance, .cards)
        model.beginProgress(.format, for: [other])
        model.devices = model.mergedDeviceScan([target, other])
        XCTAssertEqual(model.deviceListAppearance, .formatting)
        XCTAssertEqual(model.mergedDeviceScan([target, other], readingBackFormat: target.parentDisk), [target])
        model.endProgress(.format, for: target)
        XCTAssertEqual(model.deviceListAppearance, .formatting)
        model.endProgress(.format, for: other)
        XCTAssertEqual(model.deviceListAppearance, .empty)
    }

    func testFormatReadbackWaitsForMountOnTargetDiskEvenIfPathIsReused() {
        let transitions = DeviceTransitions()
        let old = noticeDevice("disk901s2", name: "toshiba")
        var new = old
        new.partitionUuid = "new-partition"
        let other = noticeDevice("disk902s2", name: "toshiba")
        XCTAssertFalse(transitions.matches([other], after: .format, device: old))
        new.isUnmounted = true
        XCTAssertFalse(transitions.matches([new], after: .format, device: old))
        new.isUnmounted = false
        XCTAssertTrue(transitions.matches([new], after: .format, device: old))
        XCTAssertTrue(transitions.matches([], after: .eject, device: old))
    }

    func testFormatReadbackExhaustionLeavesNormalEmptyState() async {
        let language = L10n.language
        defer { L10n.apply(language) }
        let model = scanModel()
        let target = sampleFormatDevice()
        let progress = model.deviceExecutionChanged(.format, on: target)
        progress(true)
        var completions = 0
        await model.refreshDevicesAfterAction(.format, device: target, scan: { _ in
            XCTAssertEqual(model.deviceListAppearance, .formatting)
            return []
        }) {
            completions += 1
            progress(false)
        }
        XCTAssertEqual(completions, 1)
        XCTAssertFalse(model.isScanningDevices)
        XCTAssertEqual(model.deviceListAppearance, .empty)
        XCTAssertEqual(model.statusText, L10n.t("status.waitingDevices"))
        XCTAssertTrue(model.operationRing.actions.isEmpty)
    }

    func testFormatWaitAndFailureDoNotLeaveStaleStatus() {
        let language = L10n.language
        defer { L10n.apply(language) }
        let model = scanModel()
        model.settings.dynamicIslandHints = false
        let target = sampleFormatDevice()
        let key = model.markBusy(target, for: .format)
        let progress = model.deviceExecutionChanged(.format, on: target)
        model.beginDeviceScan()
        model.updateStatus()
        XCTAssertEqual(model.deviceListAppearance, .scanning)
        progress(true)
        XCTAssertEqual(model.deviceListAppearance, .formatting)
        XCTAssertEqual(model.statusText, "正在格式化磁盘")
        progress(false)
        XCTAssertEqual(model.deviceListAppearance, .scanning)
        XCTAssertEqual(model.statusText, L10n.t("status.scanningDevices"))
        progress(true)
        model.endDeviceScan(published: true)
        progress(false)
        model.clearBusy(key)
        XCTAssertEqual(model.deviceListAppearance, .empty)
        XCTAssertEqual(model.statusText, L10n.t("status.waitingDevices"))
    }

    func testCancellingFormatConfirmationNeverStartsProgress() {
        let model = AppModel()
        var ran = false
        model.windowConfirm = WindowConfirm(
            title: "format",
            message: "",
            symbol: "internaldrive",
            critical: true,
            confirmTitle: "erase",
            action: { ran = true }
        )
        XCTAssertNil(model.bottomProgress.publishedKind)
        XCTAssertNil(model.progressHint)
        model.cancelWindowConfirm()
        XCTAssertNil(model.windowConfirm)
        XCTAssertNil(model.bottomProgress.publishedKind)
        XCTAssertNil(model.progressHint)
        XCTAssertFalse(ran)
    }

    func testAcceptedFormatWaitsForExecutionAndSurvivesSheetDismissal() {
        let model = AppModel()
        let device = sampleFormatDevice()
        var execution: (@MainActor (Bool) -> Void)?
        model.windowConfirm = WindowConfirm(
            title: "format",
            message: "",
            symbol: "internaldrive",
            critical: true,
            confirmTitle: "erase",
            action: { execution = model.executionProgress(.format, on: device) }
        )
        model.acceptWindowConfirm()
        XCTAssertNotNil(execution)
        XCTAssertNil(model.windowConfirm)
        XCTAssertNil(model.progressHint)
        XCTAssertNil(model.bottomProgress.publishedKind)

        execution?(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .format(names: ["toshiba 32"]))
        XCTAssertNotNil(model.progressHint)
        model.dismissWindowConfirm()
        XCTAssertEqual(model.bottomProgress.publishedKind, .format(names: ["toshiba 32"]))
        execution?(false)
        XCTAssertNil(model.progressHint)
    }

    func testCancelledRestoreBeforeExecutionDoesNotClearAnotherRestore() {
        let model = AppModel()
        let device = sampleFormatDevice()
        let running = model.executionProgress(.restore, on: device)
        let waiting = model.executionProgress(.restore, on: device)
        XCTAssertNil(model.progressHint)
        waiting(false)
        XCTAssertNil(model.progressHint)
        running(true)
        let cancelled = model.executionProgress(.restore, on: device)
        cancelled(false)
        XCTAssertEqual(model.bottomProgress.publishedKind, .restoreReadOnly(names: [device.volumeName]))
        running(false)
        XCTAssertNil(model.progressHint)
    }

    func testBatchOnlyAggregatesDuringExecutionAndPausesForNextInput() {
        let model = AppModel()
        let first = sampleFormatDevice()
        let second = sampleOtherDevice()
        let batch = model.executionProgress(.restore, on: first, remaining: [second])
        XCTAssertNil(model.progressHint)
        batch(true)
        batch(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .restoreReadOnly(names: [first.volumeName, second.volumeName]))
        batch(false)
        let next = model.executionProgress(.restore, on: second)
        XCTAssertNil(model.progressHint)
        next(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .restoreReadOnly(names: [second.volumeName]))
        next(false)
        XCTAssertNil(model.progressHint)
    }

    func testReauthorizationAndCancellationLeaveConcurrentEjectVisible() {
        let model = AppModel()
        let eject = model.executionProgress(.eject, on: sampleOtherDevice())
        eject(true)
        let device = sampleFormatDevice()
        let format = model.executionProgress(.format, on: device)
        XCTAssertEqual(model.bottomProgress.publishedKind, .eject(names: ["Other"]))
        format(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .format(names: [device.volumeName]))
        format(false)
        XCTAssertEqual(model.bottomProgress.publishedKind, .eject(names: ["Other"]))
        format(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .format(names: [device.volumeName]))
        format(false)
        format(false)
        XCTAssertEqual(model.bottomProgress.publishedKind, .eject(names: ["Other"]))
        eject(false)
        XCTAssertNil(model.progressHint)
    }

    func testOverlappingAutoAndManualMountKeepSharedVolumeUntilBothFinish() {
        let model = AppModel()
        var first = sampleFormatDevice()
        var second = sampleOtherDevice()
        first.isReadOnly = true
        second.isReadOnly = true
        let auto = model.executionProgress(.mount, on: first, remaining: [second])
        let manual = model.executionProgress(.mount, on: second)
        XCTAssertNil(model.progressHint)
        auto(true)
        manual(true)
        XCTAssertEqual(model.bottomProgress.publishedKind, .remountReadWrite(names: [first.volumeName, second.volumeName]))
        auto(false)
        XCTAssertEqual(model.bottomProgress.publishedKind, .remountReadWrite(names: [second.volumeName]))
        manual(false)
        XCTAssertNil(model.progressHint)
    }

    private func sampleOtherDevice() -> NTFSDevice {
        NTFSDevice(
            disk: "disk6s2", devicePath: "/dev/disk6s2", volume: "/Volumes/Other",
            volumeName: "Other", volumeUuid: nil, isReadOnly: false, options: "local",
            isMounted: true, isUnmounted: false, canFormat: true, capacity: nil
        )
    }

    private func sampleFormatDevice() -> NTFSDevice {
        NTFSDevice(
            disk: "disk5s2",
            devicePath: "/dev/disk5s2",
            volume: "/Volumes/toshiba 32",
            volumeName: "toshiba 32",
            volumeUuid: nil,
            isReadOnly: false,
            options: "local",
            isMounted: true,
            isUnmounted: false,
            canFormat: true,
            capacity: nil
        )
    }
}
