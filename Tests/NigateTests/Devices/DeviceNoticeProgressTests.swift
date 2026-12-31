import AppKit
import Combine
import SwiftUI
import XCTest
@testable import Nigate

func noticeDevice(_ disk: String, name: String) -> NTFSDevice {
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

    func testUpdateFailureCannotOvertakeItsQueuedStartDuringBatchProgress() throws {
        var queue = IslandNoticeQueue()
        let start = ContinuousClock.now
        queue.update(.init(enabled: true, progress: nil, toast: nil, batchProgress: "0/3"), at: start)
        queue.enqueueUpdateCheck(.init(text: "检查更新"), at: start)
        queue.enqueueUpdateCheck(.init(text: "检查失败", isError: true), at: start + .milliseconds(100))
        XCTAssertEqual(queue.current?.text, "检查更新")
        queue.advance(at: try XCTUnwrap(queue.deadline))
        XCTAssertEqual(queue.current?.text, "检查失败")
        XCTAssertTrue(queue.current?.isError == true)
        queue.advance(at: try XCTUnwrap(queue.deadline))
        XCTAssertEqual(queue.current?.text, "0/3")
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
                                          deviceKey: result.key, detail: .init(items: notice.names)))
            XCTAssertEqual(queue.deadline, end + message.minimumDuration)
            queue.advance(at: end + message.minimumDuration)
            XCTAssertNil(queue.current)
        }
    }

    func testFastBatchFailureInterruptsProgressAndGetsFullReadingTime() throws {
        let notice = batch(.unmount, title: "全卸载", count: 3)
        let start = ContinuousClock.now
        var queue = IslandNoticeQueue()
        queue.update(.init(enabled: true, progress: nil, toast: nil, batchProgress: notice.progress), at: start)
        let ready = start + .milliseconds(200)
        let failed = noticeDevice("disk5s1", name: "B").identity
        let result = notice.summary(succeeded: 1, cancelled: 1, failedIDs: [failed])
        queue.enqueueDeviceResult(result, at: ready)
        queue.update(.init(enabled: true, progress: nil, toast: nil), at: ready)
        let message = try XCTUnwrap(queue.current)
        XCTAssertEqual(message.detail?.items, ["B"])
        XCTAssertEqual(message.deviceKey?.failedIdentities, [failed])
        XCTAssertEqual(message.deviceKey?.phase, .summary(succeeded: 1, cancelled: 1, hasFailure: true))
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
    func testRapidSuccessesMergeByIdentityOnlyAfterDeduplication() throws {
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
        let merged = try XCTUnwrap(queue.current)
        XCTAssertEqual(merged.deviceKey?.identities, ["A", "B", "C"])
        XCTAssertEqual(merged.deviceKey?.phase, .summary(succeeded: 3, cancelled: 0))
        XCTAssertEqual(merged.text, "Tasks completed: 3\n" + L10n.t("devices.mount") + " 3")
        let deadline = try XCTUnwrap(queue.deadline)
        queue.advance(at: deadline - .milliseconds(1))
        XCTAssertEqual(queue.current, merged)
        queue.advance(at: deadline)
        XCTAssertNil(queue.current)
        XCTAssertNil(queue.deadline)
    }

    func testBatchProgressRefreshesInPlaceAndErrorsWaitOnlyForFormat() throws {
        var queue = IslandNoticeQueue()
        let notice = batch(.mount, title: "Mount", count: 3)
        func input(_ done: Int) -> IslandNoticeQueue.Input {
            let stage = notice.progress(processed: done)
            return .init(enabled: true, progress: nil, toast: nil, batchProgress: stage.text,
                         progressKey: stage.key, detail: stage.detail)
        }
        let start = ContinuousClock.now
        queue.update(input(0), at: start)
        let deadline = queue.deadline
        queue.update(input(1), at: start + .milliseconds(100))
        XCTAssertEqual(queue.current, .deviceResult(notice.progress(processed: 1)))
        XCTAssertEqual(queue.deadline, deadline)
        let format = DeviceNotice.Key(action: .format, identities: ["D"], phase: .progress)
        queue.update(.init(enabled: true, progress: "Format", toast: nil, progressKey: format), at: start + .seconds(1))
        queue.enqueueUpdateCheck(.init(text: "Error", isError: true), at: start + .seconds(2))
        queue.advance(at: start + .seconds(6))
        XCTAssertTrue(queue.current?.isFormatWarning == true)
        queue.update(input(2), at: start + .seconds(7))
        XCTAssertEqual(queue.current?.text, "Error")
        queue.advance(at: try XCTUnwrap(queue.deadline))
        XCTAssertEqual(queue.current, .deviceResult(notice.progress(processed: 2)))
    }

    func testProgressResumesForOriginalBatchWithoutRenewingDedupWindow() {
        let start = ContinuousClock.now
        let key = batch(.mount, title: "Mount").key(.progress)
        let owner = UUID()
        var window = DeviceNoticeWindow()
        XCTAssertTrue(window.admit(key, at: start, batchID: owner))
        XCTAssertTrue(window.admit(key, at: start + .seconds(8), batchID: owner))
        XCTAssertFalse(window.admit(key, at: start + .seconds(9), batchID: UUID()))
        XCTAssertTrue(window.admit(key, at: start + .seconds(15), batchID: UUID()))
    }

    func testLongDuplicateNamesKeepPartitionAndOverflowCount() throws {
        let name = String(repeating: "External Storage ", count: 12)
        let targets = (1...6).map { noticeDevice("disk4s\($0)", name: name) }
        let notice = DeviceNotice(batch: .mount, title: "Mount", targets: targets)
        let stage = IslandNoticeQueue.Message.deviceResult(notice.progress(processed: 2))
        let text = RootView.NoticeLayout.displayText(stage, available: 280)
        XCTAssertTrue(text.contains("2/6"))
        XCTAssertTrue(text.contains("(disk4s1)"))
        XCTAssertTrue(text.hasSuffix(L10n.t("island.more", ["count": "5"])))
        let detail = try XCTUnwrap(text.split(separator: "\n").last)
        XCTAssertLessThanOrEqual(RootView.NoticeLayout.width(String(detail)), 280)
        XCTAssertTrue(stage.text.contains("(disk4s6)"))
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
final class DeviceNoticeProgressTests: XCTestCase {
    private let a = noticeDevice("disk4s1", name: "Backup")
    private let b = noticeDevice("disk5s1", name: "Backup")

    private func makeModel() -> AppModel {
        let model = AppModel(settings: AppSettings(language: L10n.language), saveSettings: { _ in })
        model.devices = [a, b]
        return model
    }

    func testMixedTasksCountOnlyPendingBatchTargetsAndKeepFormatPriority() throws {
        let model = makeModel()
        let c = noticeDevice("disk6s1", name: "Repair")
        let d = noticeDevice("disk7s1", name: "Format")
        model.devices += [c, d]
        let notice = DeviceNotice(batch: .restore, title: "Restore", targets: [a, b])
        var batch = AppModel.BatchNotice(id: UUID(), notice: notice)
        model.islandBatches = [batch]
        model.beginProgress(.restore, for: [a])
        model.beginProgress(.repair, for: [c])
        let summary = try XCTUnwrap(model.islandProgress)
        XCTAssertTrue(summary.text.hasPrefix(L10n.t("island.active", ["count": "3"])))
        XCTAssertEqual(summary.detail?.items, [L10n.t("devices.restoreReadOnly") + " 2", L10n.t("devices.repair") + " 1"])
        XCTAssertEqual(model.bottomProgress.publishedKind, .repair(names: ["Repair"]))
        batch.outcomes[a.identity] = .succeeded
        model.updateIslandBatch(batch)
        XCTAssertEqual(model.islandProgress?.key.identities, [b.identity, c.identity])
        model.beginProgress(.format, for: [d])
        XCTAssertEqual(model.islandProgress?.key.action, .format)
        model.endProgress(.format, for: d)
        model.endProgress(.repair, for: c)
        XCTAssertEqual(model.islandProgress, notice.progress(processed: 1))
        model.endProgress(.restore, for: a)
        model.islandBatches = []
        XCTAssertNil(model.islandProgress)
    }

    func testDifferentFailedVolumesWithIdenticalCountsDoNotDeduplicate() {
        let model = makeModel()
        let notice = DeviceNotice(batch: .restore, title: "Restore", targets: [a, b])
        var received: [DeviceNotice.Result] = []
        let subscription = model.deviceResults.sink { received.append($0) }
        defer { subscription.cancel() }
        for failed in [a, b, a] {
            var batch = AppModel.BatchNotice(id: UUID(), notice: notice)
            batch.outcomes = [a.identity: .succeeded, b.identity: .succeeded]
            batch.outcomes[failed.identity] = .failed
            model.publishBatchResult(batch.result)
        }
        XCTAssertEqual(received.map { $0.key.failedIdentities }, [[a.identity], [b.identity]])
        XCTAssertEqual(received.compactMap { $0.detail?.items }, [["Backup (disk4s1)"], ["Backup (disk5s1)"]])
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

    func testAutomaticMountKeepsOneIslandNoticeAcrossSiblingVolumes() async {
        let model = makeModel()
        var first = noticeDevice("disk4s2", name: "Untitled")
        var second = noticeDevice("disk4s3", name: "Untitled 1")
        first.isReadOnly = true
        second.isReadOnly = true
        model.devices = [first, second]
        let title = L10n.t("devices.mountAll")
        let names = "disk4 › Untitled" + L10n.t("messages.nameListSeparator") + "Untitled 1"
        var received: [DeviceNotice.Result] = []
        let subscription = model.deviceResults.sink { received.append($0) }
        defer { subscription.cancel() }
        var batchIDs = Set<UUID>()
        let completed = await model.runAutomaticMounts(model.devices) { device, remaining, batch in
            guard let batch else { XCTFail("同盘应复用批量提示"); return .failed }
            batchIDs.insert(batch.id)
            let progress = model.deviceExecutionChanged(.mount, on: device, remaining: remaining, batch: batch)
            if device == first { XCTAssertNil(model.islandProgress) }
            progress(true)
            XCTAssertEqual(model.islandProgress?.text, batch.notice.progress(processed: device == first ? 0 : 1).text)
            XCTAssertEqual(model.islandProgress?.key.identities, [first.identity, second.identity])
            XCTAssertTrue(model.islandProgress?.isBatch == true)
            XCTAssertNotNil(model.progressHint)
            progress(false)
            XCTAssertNil(model.progressHint)
            XCTAssertEqual(model.islandProgress, batch.progress)
            XCTAssertTrue(received.isEmpty)
            return .succeeded
        }
        XCTAssertTrue(completed)
        XCTAssertEqual(batchIDs.count, 1)
        XCTAssertEqual(received.map(\.text), ["\(title) · ✓ 2/2\n\(names)"])
        XCTAssertTrue(model.islandBatches.isEmpty)
        XCTAssertNil(model.islandProgress)
        XCTAssertFalse(model.deviceNoticeWindow.deadlines.keys.contains { $0.identities.count == 1 })
    }

    func testAutomaticMountOnlyGroupsPendingSiblingsAndPreservesOrder() async {
        let model = makeModel()
        let sibling = noticeDevice("disk4s2", name: "Backup")
        let excluded = noticeDevice("disk5s2", name: "Keep read-only")
        let pending = [a, b, sibling]
        model.devices = pending + [excluded]
        var order: [String] = []
        var received: [DeviceNotice.Result] = []
        let subscription = model.deviceResults.sink { received.append($0) }
        defer { subscription.cancel() }
        let completed = await model.runAutomaticMounts(pending) { device, remaining, batch in
            order.append(device.disk)
            XCTAssertEqual(Array(remaining), Array(pending.dropFirst(order.count)))
            if device == self.b {
                XCTAssertNil(batch)
                XCTAssertTrue(model.islandBatches.isEmpty)
            } else {
                XCTAssertEqual(batch?.notice.identities, [self.a.identity, sibling.identity])
                XCTAssertEqual(batch?.notice.names, ["disk4 › Backup (disk4s1)", "disk4 › Backup (disk4s2)"])
            }
            let progress = model.deviceExecutionChanged(.mount, on: device, remaining: remaining, batch: batch)
            progress(true)
            progress(false)
            return device == sibling ? .skipped : .succeeded
        }
        XCTAssertTrue(completed)
        XCTAssertEqual(order, pending.map(\.disk))
        XCTAssertEqual(received.map(\.key.phase), [.summary(succeeded: 1, cancelled: 0, hasFailure: false)])
        XCTAssertNil(model.islandProgress)
    }

    func testAutomaticMountHonorsCancellationHintsAndIgnoresSkippedBatches() async {
        let model = makeModel()
        let targets = [a, noticeDevice("disk4s2", name: "Data")]
        var received: [DeviceNotice.Result] = []
        let subscription = model.deviceResults.sink { received.append($0) }
        defer { subscription.cancel() }
        _ = await model.runAutomaticMounts(targets) { _, _, _ in .skipped }
        _ = await model.runAutomaticMounts(targets) { _, _, _ in .cancelled }
        XCTAssertTrue(received.isEmpty)
        model.settings.dynamicIslandCancellationHints = true
        _ = await model.runAutomaticMounts(targets) { _, _, _ in .cancelled }
        XCTAssertEqual(received.map(\.key.phase), [.cancelled])
        XCTAssertTrue(model.islandBatches.isEmpty)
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
        model.publishBatchResult(batch.summary(succeeded: 0, cancelled: 2))
        model.settings.dynamicIslandCancellationHints = true
        model.settings.dynamicIslandHints = false
        model.showCancelledAction(single)
        model.publishBatchResult(batch.summary(succeeded: 2, cancelled: 0))
        XCTAssertTrue(received.isEmpty)
        model.settings.dynamicIslandHints = true
        let execute = model.executionProgress(.restore, on: a)
        execute(true)
        XCTAssertEqual(model.islandProgress?.key, single.key(.progress))
        execute(false)
        model.showCancelledAction(single)
        model.publishDeviceResult(success)
        model.showCancelledAction(single)
        model.publishBatchResult(batch.summary(succeeded: 0, cancelled: 2))
        model.publishBatchResult(batch.summary(succeeded: 2, cancelled: 0))
        XCTAssertEqual(received, [single.cancellation, success, batch.cancellation,
                                  batch.summary(succeeded: 2, cancelled: 0)])
        XCTAssertEqual(model.toast, AppToast(text: "existing"))
    }
}
