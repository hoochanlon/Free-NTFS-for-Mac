import SwiftUI
import XCTest
@testable import Nigate

final class TrayDeviceStatusTests: XCTestCase {
    func testStatusRowsKeepOrderAndIncludeZeroCounts() {
        let writable = trayDevice(mounted: true, readOnly: false)
        let readOnly = trayDevice(mounted: true, readOnly: true)
        let unmounted = trayDevice(mounted: false, readOnly: true)

        let rows = DeviceFleetStatus.Counts.tally(Array(repeating: writable, count: 4)).rows
        XCTAssertEqual(rows.map(\.tone), [.unmounted, .readOnly, .readWrite])
        XCTAssertEqual(rows.map(\.count), [0, 0, 4])
        XCTAssertEqual(DeviceFleetStatus.Counts.tally([unmounted]).rows.map(\.count), [1, 0, 0])
        let mixed = DeviceFleetStatus.Counts.tally([writable, unmounted, readOnly, writable, readOnly, writable])
        XCTAssertEqual(mixed.rows.map(\.count), [1, 2, 3])
    }

    func testReadyStatusIgnoresUnmountedDevices() {
        XCTAssertEqual(DeviceFleetStatus(devices: []), .ready)
        XCTAssertEqual(DeviceFleetStatus(devices: [trayDevice(mounted: false, readOnly: true)]), .ready)
    }

    func testAllReadWriteStatus() {
        XCTAssertEqual(
            DeviceFleetStatus(devices: [trayDevice(mounted: true, readOnly: false)]),
            .allReadWrite
        )
    }

    func testAllReadOnlyStatus() {
        XCTAssertEqual(
            DeviceFleetStatus(devices: [trayDevice(mounted: true, readOnly: true)]),
            .allReadOnly
        )
    }

    func testMixedStatus() {
        XCTAssertEqual(
            DeviceFleetStatus(devices: [
                trayDevice(disk: "disk1s1", mounted: true, readOnly: false),
                trayDevice(disk: "disk2s1", mounted: true, readOnly: true)
            ]),
            .mixed
        )
    }

    func testUnmountedWithReadWriteIsHalfGreen() {
        XCTAssertEqual(
            DeviceFleetStatus(devices: [
                trayDevice(disk: "disk4s2", mounted: true, readOnly: false),
                trayDevice(disk: "disk5s2", mounted: true, readOnly: false),
                trayDevice(disk: "disk4s1", mounted: false, readOnly: true)
            ]),
            .readWriteUnmounted
        )
        XCTAssertEqual(
            DeviceFleetStatus(devices: [
                trayDevice(disk: "disk4s2", mounted: true, readOnly: false),
                trayDevice(disk: "disk4s1", mounted: false, readOnly: true)
            ]).tones,
            [.readWrite, .unmounted]
        )
    }

    func testUnmountedWithOnlyReadOnlyMountsIsHalfOrange() {
        XCTAssertEqual(
            DeviceFleetStatus(devices: [
                trayDevice(disk: "disk4s1", mounted: true, readOnly: true),
                trayDevice(disk: "disk5s1", mounted: false, readOnly: true)
            ]),
            .readOnlyUnmounted
        )
        XCTAssertEqual(
            DeviceFleetStatus(devices: [
                trayDevice(disk: "disk4s1", mounted: true, readOnly: true),
                trayDevice(disk: "disk5s1", mounted: false, readOnly: true)
            ]).tones,
            [.readOnly, .unmounted]
        )
    }

    /// 三种都在：等宽三色，顺序固定为读写、只读、已卸载。不按数量切。
    func testThreeStatesKeepGreenOrangeGrayOrder() {
        let status = DeviceFleetStatus(devices: [
            trayDevice(disk: "disk4s1", mounted: true, readOnly: false),
            trayDevice(disk: "disk4s2", mounted: true, readOnly: false),
            trayDevice(disk: "disk5s1", mounted: true, readOnly: true),
            trayDevice(disk: "disk6s1", mounted: false, readOnly: true)
        ])
        XCTAssertEqual(status, .mixedUnmounted)
        XCTAssertEqual(status.tones, [.readWrite, .readOnly, .unmounted])
    }

    func testMixedActivityRowsSplitAndReturnToSingleState() {
        let previous = L10n.language
        L10n.apply(.zhCN)
        defer { L10n.apply(previous) }

        let mixed = DeviceFleetStatus.Activity(generalActivity: 2, deleting: 1)
        XCTAssertEqual(mixed.mixedLines.map(\.text), ["2 个卷正在活动中", "1 个卷正在删除数据"])
        XCTAssertEqual(mixed.mixedLines.map(\.kind), [.generalActivity, .deleting])
        XCTAssertTrue(DeviceFleetStatus.Activity(generalActivity: 1, deleting: 0).mixedLines.isEmpty)
        XCTAssertTrue(DeviceFleetStatus.Activity(generalActivity: 0, deleting: 1).mixedLines.isEmpty)
        XCTAssertTrue(DeviceFleetStatus.Activity(generalActivity: 0, deleting: 0).mixedLines.isEmpty)
    }

    func testActivityCountsVolumesAndPrioritizesDeletionPerVolume() {
        let previous = L10n.language
        L10n.apply(.zhCN)
        defer { L10n.apply(previous) }

        let sandisk = trayDevice(disk: "disk4s2", mounted: true, readOnly: false)
        let partition = trayDevice(disk: "disk4s3", mounted: true, readOnly: false)
        let toshiba = trayDevice(disk: "disk5s2", mounted: true, readOnly: false)
        let devices = [sandisk, partition, toshiba]
        let start = Date(timeIntervalSince1970: 1_000)
        var now = start
        var tracker = DiskActivityTracker()
        func activity(io: Set<String> = [], copies: Set<String> = []) -> DeviceFleetStatus.Activity {
            DeviceFleetStatus.Activity.tally(devices, ioDisks: io, copyingPaths: copies, tracker: tracker, at: now)
        }

        XCTAssertEqual(activity(io: ["disk4"]).text, "2 个卷正在活动中")
        XCTAssertEqual(activity(copies: [sandisk.volume]).text, "1 个卷正在活动中")
        tracker.note(.generalActivity, for: partition.devicePath, at: now)
        XCTAssertEqual(activity(io: ["disk4"], copies: [partition.volume]).text, "1 个卷正在活动中")
        XCTAssertEqual(activity(io: ["disk4"], copies: [sandisk.volume]).text, "2 个卷正在活动中")
        XCTAssertEqual(activity(io: ["disk4", "disk5"]).text, "2 个卷正在活动中")

        // 错开采样，让另外两个卷的删除状态在分区写入保护期结束时仍然有效。
        now = start.addingTimeInterval(DiskActivity.hold / 2)
        tracker.note(.deleting, for: sandisk.devicePath, at: now)
        XCTAssertEqual(activity(io: ["disk4"], copies: [sandisk.volume]).text, "1 个卷活动中 · 1 个卷删除中")
        XCTAssertEqual(activity(io: ["disk4", "disk5"]).text, "2 个卷活动中 · 1 个卷删除中")
        tracker.note(.deleting, for: toshiba.devicePath, at: now)
        XCTAssertEqual(activity(io: ["disk4", "disk5"]).text, "1 个卷活动中 · 2 个卷删除中")

        // 写入期间的临时文件消失不算删除；保护期结束后需要新的删除事件。
        tracker.note(.deleting, for: partition.devicePath, at: now)
        XCTAssertEqual(activity(io: ["disk4", "disk5"]).text, "1 个卷活动中 · 2 个卷删除中")
        now = start.addingTimeInterval(DiskActivity.hold)
        XCTAssertEqual(activity(io: ["disk4", "disk5"]).text, "2 个卷正在删除数据")
        tracker.note(.deleting, for: partition.devicePath, at: now)
        XCTAssertEqual(activity(io: ["disk4", "disk5"]).text, "3 个卷正在删除数据")
        XCTAssertEqual(DeviceFleetStatus(devices: devices).tones, [.readWrite])
    }

    func testActivityLightsFollowVolumesWithoutChangingTotals() {
        let first = trayDevice(disk: "disk6s2", mounted: true, readOnly: false)
        let second = trayDevice(disk: "disk6s3", mounted: true, readOnly: false)
        let devices = [first, second]
        let now = Date()
        var tracker = DiskActivityTracker()
        func snapshot(copying: Set<String> = []) -> DeviceFleetStatus.ActivitySnapshot {
            .init(devices, ioDisks: ["disk6"], copyingPaths: copying, tracker: tracker, at: now)
        }
        let cards = DeviceFleetStatus.cards(in: devices, collapsed: ["disk6"])
        guard case .disk(let group)? = cards.first else { return XCTFail("Expected collapsed disk6") }

        let diskOnly = snapshot()
        XCTAssertEqual(diskOnly.kind(for: first), .generalActivity)
        XCTAssertEqual(diskOnly.kind(for: second), .generalActivity)
        XCTAssertEqual(diskOnly.kind(for: group), .generalActivity)
        XCTAssertEqual(diskOnly.counts, DeviceFleetStatus.Activity(generalActivity: 2, deleting: 0))
        let before = snapshot(copying: [first.volume])
        let after = snapshot(copying: [second.volume])
        XCTAssertEqual(before.counts, after.counts)
        XCTAssertNotEqual(before, after)
        XCTAssertEqual(before.kind(for: first), .generalActivity)
        XCTAssertEqual(after.kind(for: first), .idle)
        XCTAssertEqual(after.kind(for: second), .generalActivity)

        tracker.note(.deleting, for: first.devicePath, at: now)
        let mixed = snapshot(copying: [first.volume, second.volume])
        XCTAssertEqual(mixed.kind(for: first), .deleting)
        XCTAssertEqual(mixed.kind(for: second), .generalActivity)
        XCTAssertEqual(mixed.kind(for: group), .deleting)
        let expired = DeviceFleetStatus.ActivitySnapshot(
            devices, ioDisks: [], copyingPaths: [], tracker: tracker, at: now.addingTimeInterval(DiskActivity.hold)
        )
        XCTAssertEqual(expired.kind(for: group), .idle)
        XCTAssertEqual(expired.kind(for: first), .idle)
    }

    func testActivityLightsUseWholeDiskIOOnlyForSingleMountedVolume() {
        let first = trayDevice(disk: "disk6s2", mounted: true, readOnly: true)
        let unmounted = trayDevice(disk: "disk6s3", mounted: false, readOnly: true)
        let snapshot = DeviceFleetStatus.ActivitySnapshot(
            [first, unmounted], ioDisks: ["disk6"], copyingPaths: [], tracker: DiskActivityTracker()
        )
        XCTAssertEqual(snapshot.kind(for: first), .generalActivity)
        XCTAssertEqual(snapshot.kind(for: unmounted), .idle)
    }

    func testScanWindowDropsWholeDiskIOSoOtherVolumesStayIdle() {
        let sandisk = trayDevice(disk: "disk4s2", mounted: true, readOnly: false)
        let toshiba = trayDevice(disk: "disk5s2", mounted: true, readOnly: false)
        let first = trayDevice(disk: "disk6s2", mounted: true, readOnly: false)
        let second = trayDevice(disk: "disk6s3", mounted: true, readOnly: false)
        let devices = [sandisk, toshiba, first, second]
        let probing = DeviceFleetStatus.ActivitySnapshot(
            devices, ioDisks: ["disk4", "disk5", "disk6"], copyingPaths: [], tracker: DiskActivityTracker()
        )
        XCTAssertEqual(probing.counts.generalActivity, 4)
        let duringScan = DeviceFleetStatus.ActivitySnapshot(
            devices, ioDisks: [], copyingPaths: [], tracker: DiskActivityTracker()
        )
        XCTAssertEqual(duringScan.counts, DeviceFleetStatus.Activity(generalActivity: 0, deleting: 0))
        XCTAssertTrue(devices.allSatisfy { duringScan.kind(for: $0) == .idle })
    }

    func testAccumulatedDeletionAndDiskIOProduceMixedRows() {
        let previous = L10n.language
        L10n.apply(.zhCN)
        defer { L10n.apply(previous) }

        let initial = Capacity(total: 10_000_000, used: 5_000_000, available: 5_000_000)
        var deleting = trayDevice(disk: "disk4s2", mounted: true, readOnly: false)
        let deviceWithDiskIO = trayDevice(disk: "disk5s2", mounted: true, readOnly: false)
        deleting.capacity = initial
        var sampler = CapacityActivitySampler()
        var tracker = DiskActivityTracker()
        let now = Date()
        for step in 1...4 {
            let change = Int64(step) * 80_000
            let next = Capacity(total: initial.total, used: initial.used - change, available: initial.available + change)
            let activities = sampler.activities([deleting, deviceWithDiskIO], samples: [deleting.devicePath: next])
            for (path, kind) in activities { tracker.note(kind, for: path, at: now) }
            deleting.capacity = next
        }
        let activity = DeviceFleetStatus.Activity.tally(
            [deleting, deviceWithDiskIO], ioDisks: ["disk4", "disk5"], copyingPaths: [], tracker: tracker, at: now
        )
        XCTAssertEqual(activity.mixedLines.map(\.text), ["1 个卷正在活动中", "1 个卷正在删除数据"])
        XCTAssertEqual(activity.mixedLines.map(\.kind), [.generalActivity, .deleting])
    }

    func testActivityExpiresIndependentlyAndIgnoresUnmountedDisks() {
        let first = trayDevice(disk: "disk4s2", mounted: true, readOnly: false)
        let second = trayDevice(disk: "disk5s2", mounted: true, readOnly: false)
        let unmounted = trayDevice(disk: "disk6s1", mounted: false, readOnly: true)
        let now = Date()
        var tracker = DiskActivityTracker()
        tracker.note(.generalActivity, for: first.devicePath, at: now)
        tracker.note(.generalActivity, for: second.devicePath, at: now.addingTimeInterval(1))
        tracker.note(.deleting, for: unmounted.devicePath, at: now.addingTimeInterval(1))
        func activity(after seconds: TimeInterval) -> DeviceFleetStatus.Activity {
            DeviceFleetStatus.Activity.tally([first, second, unmounted], ioDisks: ["disk6", "disk7"],
                copyingPaths: ["/Volumes/Removed"], tracker: tracker, at: now.addingTimeInterval(seconds))
        }
        XCTAssertEqual(activity(after: 1), .init(generalActivity: 2, deleting: 0))
        XCTAssertEqual(activity(after: DiskActivity.hold), .init(generalActivity: 1, deleting: 0))
        XCTAssertNil(activity(after: DiskActivity.hold + 1).text)
    }

    func testSharedDiskBadgeTracksVolumesInTheList() {
        let first = trayDevice(disk: "disk6s2", mounted: true, readOnly: false)
        let second = trayDevice(disk: "disk6s3", mounted: true, readOnly: false)
        let unmounted = trayDevice(disk: "disk6s3", mounted: false, readOnly: true)
        let other = trayDevice(disk: "disk60s2", mounted: true, readOnly: false)

        XCTAssertTrue(DeviceFleetStatus.sharedParentDisks(in: [first]).isEmpty)
        XCTAssertEqual(DeviceFleetStatus.sharedParentDisks(in: [first, other, second]), ["disk6"])
        XCTAssertEqual(DeviceFleetStatus.sharedParentDisks(in: [first, other, unmounted]), ["disk6"])
        XCTAssertTrue(DeviceFleetStatus.sharedParentDisks(in: [first, other]).isEmpty)

        var mixed = first
        mixed.diskLayout = WholeDiskLayout(disk: "disk6", partitions: [
            .ntfs(first),
            DiskDataPartition(disk: "disk6s1", name: "Ventoy", filesystem: "ExFAT", isNTFS: false, isMounted: true)
        ])
        XCTAssertEqual(DeviceFleetStatus.sharedParentDisks(in: [mixed, other]), ["disk6"])
        XCTAssertEqual(DeviceFleetStatus.sharedParentDisks(in: [mixed]), ["disk6"])
    }

    @MainActor
    func testConfirmationVolumeListStopsGrowingAtFiveRows() {
        func height(_ rows: [String]) -> CGFloat {
            let view = ConfirmationVolumeList(rows: rows).frame(width: 380)
            return NSHostingView(rootView: view).fittingSize.height
        }

        let rows = (1...100).map { "• Volume \($0) (disk6s\($0))" }
        let one = height([rows[0]])
        let five = height(Array(rows.prefix(5)))
        XCTAssertGreaterThan(one, 0)
        XCTAssertGreaterThan(five, height(Array(rows.prefix(4))))
        XCTAssertEqual(height(Array(rows.prefix(6))), five, accuracy: 0.5)
        XCTAssertEqual(height(rows), five, accuracy: 0.5)
        let longName = String(repeating: "Volume", count: 50)
        XCTAssertEqual(height(["• \(longName) (disk6s1)"]), one, accuracy: 0.5)
    }

    func testMixedDiskFormatWarningSummarizesWithoutDroppingPartitions() {
        var selected = trayDevice(disk: "disk6s1", mounted: true, readOnly: false)
        let others = (2...100).map { index in
            DiskDataPartition(disk: "disk6s\(index)", name: "Data \(index)", filesystem: "ExFAT",
                              isNTFS: false, isMounted: true)
        }
        selected.diskLayout = WholeDiskLayout(disk: "disk6", partitions: [.ntfs(selected)] + others)

        let warning = selected.formatConfirmationMessage
        XCTAssertTrue(warning.contains("Data 5 (ExFAT)"))
        XCTAssertTrue(warning.contains("+95"))
        XCTAssertFalse(warning.contains("Data 100"))
        let rows = selected.wholeDiskVolumeRows(in: [selected])
        XCTAssertEqual(rows.count, 100)
        XCTAssertEqual(rows.last, "• Data 100 (disk6s100 · ExFAT)")
    }

    func testWholeDiskConfirmationListsOnlyVolumesOnSelectedDisk() {
        var selected = trayDevice(disk: "disk6s2", mounted: true, readOnly: false)
        selected.volumeName = "Untitled"
        var sibling = trayDevice(disk: "disk6s3", mounted: true, readOnly: true)
        sibling.volumeName = "Untitled 1"
        var other = trayDevice(disk: "disk5s2", mounted: true, readOnly: false)
        other.volumeName = "toshiba 32"

        XCTAssertEqual(selected.wholeDiskVolumeRows(in: [other, sibling, selected]), [
            "• Untitled (disk6s2)", "• Untitled 1 (disk6s3)"
        ])
        other.volumeName = selected.volumeName
        sibling.volumeName = selected.volumeName
        XCTAssertEqual(sibling.wholeDiskVolumeRows(in: [other, selected, sibling]), [
            "• Untitled (disk6s3)", "• Untitled (disk6s2)"
        ])
    }

    func testFormatConfirmationWarnsAboutWholeDiskWithOnlyOneVisibleVolume() {
        let previous = L10n.language
        L10n.apply(.zhCN)
        defer { L10n.apply(previous) }

        var selected = trayDevice(disk: "disk6s2", mounted: true, readOnly: false)
        selected.volumeName = "Untitled"
        XCTAssertEqual(selected.wholeDiskVolumeRows(in: [selected]), ["• Untitled (disk6s2)"])

        let title = L10n.t("devices.formatConfirm", ["disk": selected.parentDisk])
        let warning = selected.formatConfirmationMessage
        XCTAssertTrue(title.contains("整块磁盘（disk6）"))
        XCTAssertTrue(warning.contains("抹掉所有分区及其数据，包括“Untitled”"))
        XCTAssertTrue(warning.contains("非 NTFS 分区"))
        XCTAssertTrue(warning.contains("无法撤销"))
        XCTAssertTrue(warning.contains("备份"))
        XCTAssertEqual(L10n.t("devices.eraseDisk"), "抹掉并格式化整盘")

        selected.diskLayout = WholeDiskLayout(disk: "disk6", partitions: [
            DiskDataPartition(disk: "disk6s2", name: "Untitled", filesystem: "NTFS", isNTFS: true, isMounted: true),
            DiskDataPartition(disk: "disk6s1", name: "Ventoy", filesystem: "ExFAT", isNTFS: false, isMounted: true)
        ])
        XCTAssertEqual(selected.wholeDiskVolumeRows(in: [selected]), [
            "• Untitled (disk6s2 · NTFS)", "• Ventoy (disk6s1 · ExFAT)"
        ])
        XCTAssertTrue(selected.formatConfirmationMessage.contains("包括“Untitled”和 Ventoy (ExFAT)"))
        XCTAssertTrue(selected.ejectConfirmationMessage.contains("下面列出的非 NTFS 卷"))
        XCTAssertTrue(selected.ejectConfirmationMessage.hasSuffix("\n\n此设备上的数据分区:"))
        XCTAssertEqual(selected.diskLayout?.mixedHint, "含 ExFAT")
        XCTAssertEqual(selected.diskLayout?.neighborFilesystemLabels, ["ExFAT"])

        let collapsed = DeviceFleetStatus.cards(in: [selected], collapsed: ["disk6"])
        guard case .disk(let group) = collapsed.first else {
            return XCTFail("混合盘应能折叠成整盘卡")
        }
        XCTAssertTrue(group.isMixed)
        XCTAssertEqual(group.filesystemLabels, ["NTFS", "ExFAT"])
        XCTAssertEqual(group.headerBadges(volumeLabel: "Volumes"), ["NTFS", "ExFAT"])
    }

    func testMixedDiskBadgesListEachFormatOnceWithNTFSFirst() {
        let formats = ["ExFAT", "NTFS", "APFS", "NTFS", "ExFAT", "FAT32"]
        let partitions = formats.enumerated().map { index, format in
            DiskDataPartition(
                disk: "disk6s\(index + 1)", name: "Data", filesystem: format,
                isNTFS: format == "NTFS", isMounted: index != 2
            )
        }
        let layout = WholeDiskLayout(disk: "disk6", partitions: partitions)
        let volumes = ["disk6s4", "disk6s2"].map { disk in
            var volume = trayDevice(disk: disk, mounted: true, readOnly: false)
            volume.diskLayout = layout
            return volume
        }
        for collapsed: Set<String> in [[], ["disk6"]] {
            let cards = DeviceFleetStatus.cards(in: volumes, collapsed: collapsed)
            guard case .disk(let group) = cards.first else { return XCTFail("混合盘应保留整盘卡") }
            XCTAssertEqual(group.filesystemLabels.first, "NTFS")
            XCTAssertEqual(group.filesystemLabels.count, 4)
            XCTAssertEqual(Set(group.filesystemLabels), Set(formats))
            XCTAssertEqual(group.headerBadges(volumeLabel: "Volumes"), group.filesystemLabels + ["Volumes"])
            XCTAssertEqual(group.volumes, volumes)
        }
        let ntfsOnly = ["disk5s1", "disk5s2"].map { trayDevice(disk: $0, mounted: true, readOnly: false) }
        guard case .disk(let group) = DeviceFleetStatus.cards(in: ntfsOnly, collapsed: []).first else {
            return XCTFail("多卷 NTFS 应保留整盘卡")
        }
        XCTAssertTrue(group.filesystemLabels.isEmpty)
        XCTAssertEqual(group.headerBadges(volumeLabel: "Volumes"), ["Volumes"])
    }

    @MainActor
    func testMixedDiskBadgeLayoutWrapsOnlyInMainWindow() {
        let labels = ["NTFS", "ExFAT", "APFS", "FAT32"]
        let tray = DiskFilesystemBadges(labels: labels, color: .purple, density: .tray)
        XCTAssertEqual(tray.trayLabels(limit: 2, more: "More"), ["NTFS", "ExFAT", "More"])
        XCTAssertEqual(tray.trayLabels(limit: 1, more: "More"), ["NTFS", "More"])
        XCTAssertEqual(tray.trayLabels(limit: 0, more: "More"), ["More"])
        let pair = DiskFilesystemBadges(labels: ["NTFS", "ExFAT"], color: .purple, density: .tray)
        XCTAssertEqual(pair.trayLabels(limit: 2, more: "More"), ["NTFS", "ExFAT"])

        func height(_ density: DeviceCardDensity, width: CGFloat) -> CGFloat {
            let badges = DiskFilesystemBadges(labels: labels, color: .purple, density: density)
            let host = NSHostingView(rootView: badges.frame(width: width).fixedSize(horizontal: false, vertical: true))
            return host.fittingSize.height
        }
        XCTAssertGreaterThan(height(.full, width: 84), height(.full, width: 420))
        let singleRow = height(.tray, width: 420)
        XCTAssertGreaterThan(singleRow, 0)
        XCTAssertEqual(height(.tray, width: 84), singleRow)
        XCTAssertEqual(height(.tray, width: 44), singleRow)
    }

    func testSharedParentDisksFollowVolumeChanges() {
        let first = trayDevice(disk: "disk6s2", mounted: true, readOnly: false)
        let sibling = trayDevice(disk: "disk6s3", mounted: false, readOnly: true)
        let other = trayDevice(disk: "disk60s1", mounted: true, readOnly: true)
        let otherSibling = trayDevice(disk: "disk60s2", mounted: true, readOnly: false)
        let devices = [first, sibling, other, otherSibling]
        XCTAssertEqual(DeviceFleetStatus.sharedParentDisks(in: [other, otherSibling, first]), ["disk60"])
        XCTAssertEqual(DeviceFleetStatus.sharedParentDisks(in: devices), ["disk6", "disk60"])
        XCTAssertEqual(DeviceFleetStatus.sharedParentDisks(in: [first, sibling, other]), ["disk6"])
        XCTAssertTrue(DeviceFleetStatus.sharedParentDisks(in: [first, other]).isEmpty)
    }

    func testDiskGroupTypeStaysMixedOrNTFSOnlyAfterReordering() {
        var mixed = trayDevice(disk: "disk6s2", mounted: true, readOnly: false)
        mixed.diskLayout = WholeDiskLayout(disk: "disk6", partitions: [
            DiskDataPartition(disk: "disk6s2", name: "Data", filesystem: "NTFS", isNTFS: true, isMounted: true),
            DiskDataPartition(disk: "disk6s1", name: "Ventoy", filesystem: "ExFAT", isNTFS: false, isMounted: true)
        ])
        let first = trayDevice(disk: "disk60s1", mounted: true, readOnly: true)
        let second = trayDevice(disk: "disk60s2", mounted: true, readOnly: false)
        for devices in [[mixed, first, second], [second, first, mixed], [second, mixed, first]] {
            let parents: Set<String> = ["disk6", "disk60"]
            XCTAssertEqual(DeviceFleetStatus.sharedParentDisks(in: devices), parents)
            let expected = devices.first == mixed ? ["disk6", "disk60"] : ["disk60", "disk6"]
            for collapsed in [parents, ["disk6"], ["disk60"], []] {
                let cards = DeviceFleetStatus.cards(in: devices, collapsed: collapsed)
                XCTAssertEqual(cards.count, 2)
                XCTAssertEqual(cards.map(\.id), expected)
                for card in cards {
                    guard case .disk(let group) = card else { return XCTFail("混合盘和多卷盘都应保留整盘卡") }
                    XCTAssertEqual(group.isCollapsed, collapsed.contains(card.id), card.id)
                    XCTAssertEqual(group.isMixed, card.id == "disk6", card.id)
                    XCTAssertEqual(group.volumes, devices.filter { $0.parentDisk == card.id })
                }
            }
        }
    }

    func testEjectConfirmationShowsDataPartitionsForMountedAndUnmountedVolumes() {
        let previous = L10n.language
        L10n.apply(.zhCN)
        defer { L10n.apply(previous) }

        let mounted = trayDevice(disk: "disk6s2", mounted: true, readOnly: false)
        let unmounted = trayDevice(disk: "disk6s3", mounted: false, readOnly: true)
        XCTAssertEqual(L10n.t("devices.ejectConfirm", ["disk": mounted.parentDisk]), "确定要推出整个设备（disk6）吗？")
        let expected = L10n.t("devices.ejectConfirmNote") + "\n\n此设备上的数据分区:"
        XCTAssertEqual(mounted.ejectConfirmationMessage, expected)
        XCTAssertEqual(unmounted.ejectConfirmationMessage, expected)
    }

    func testStatusTextDescribesUnmountedInsteadOfReadOnly() {
        let previous = L10n.language
        L10n.apply(.zhCN)
        defer { L10n.apply(previous) }

        let unmounted = trayDevice(disk: "disk4s1", mounted: false, readOnly: true)
        let readWrite = trayDevice(disk: "disk5s2", mounted: true, readOnly: false)
        let readWriteSibling = trayDevice(disk: "disk5s1", mounted: true, readOnly: false)
        let readOnly = trayDevice(disk: "disk6s1", mounted: true, readOnly: true)

        XCTAssertEqual(
            DeviceFleetStatus.text(devices: [readWrite, readWriteSibling, unmounted]),
            "1 个卷已卸载"
        )
        XCTAssertEqual(
            DeviceFleetStatus.text(devices: [unmounted]),
            "1 个卷已卸载"
        )
        XCTAssertEqual(
            DeviceFleetStatus.text(devices: [readOnly, unmounted]),
            "1 个只读 · 1 个已卸载"
        )
        XCTAssertEqual(
            DeviceFleetStatus.text(devices: [readWrite]),
            "1 个卷就绪"
        )
        XCTAssertEqual(
            DeviceFleetStatus.text(devices: [readWrite, readWriteSibling]),
            "2 个卷就绪"
        )
        XCTAssertEqual(
            DeviceFleetStatus.text(devices: [readOnly, readWrite]),
            "1 个卷只读"
        )
        XCTAssertEqual(
            DeviceFleetStatus.text(devices: [readWrite, readOnly, unmounted]),
            "1 读写 · 1 只读 · 1 已卸载"
        )
    }

    func testWholeDiskSizeIsQueriedOncePerSharedDiskAndSeparateFromNTFSUsage() async throws {
        var first = trayDevice(disk: "disk6s2", mounted: true, readOnly: false)
        var second = trayDevice(disk: "disk6s3", mounted: true, readOnly: true)
        first.capacity = Capacity(total: 60, used: 15, available: 45)
        second.capacity = Capacity(total: 40, used: 20, available: 20)
        let other = trayDevice(disk: "disk60s2", mounted: true, readOnly: true)
        let single = trayDevice(disk: "disk5s1", mounted: true, readOnly: true)
        let offline = trayDevice(disk: "disk60s3", mounted: false, readOnly: true)
        let volumes = [first, other, single, second, offline]
        var requests: [String] = []
        let sized = await DeviceScanner.withWholeDiskSizes(volumes) { disk in
            requests.append(disk)
            if disk == "disk5" { return "" }
            return self.diskList(disk, size: disk == "disk6" ? 123_060_000_000 : 256_000_000_000)
        }
        XCTAssertEqual(requests.sorted(), ["disk5", "disk6", "disk60"])
        XCTAssertEqual(sized.map(\.disk), volumes.map(\.disk))
        XCTAssertEqual(sized.map(\.wholeDiskBytes), [123_060_000_000, 256_000_000_000, nil, 123_060_000_000, 256_000_000_000])
        XCTAssertEqual(sized.map(\.partitionBytes), [66_190_000_000, 66_190_000_000, nil, 56_660_000_000, 56_660_000_000])
        let cards = DeviceFleetStatus.cards(in: sized, collapsed: ["disk6", "disk60", "disk5"])
        XCTAssertEqual(cards.map(\.id), ["disk6", "disk60", single.devicePath])
        guard case .disk(let six) = cards[0], case .disk(let sixty) = cards[1] else {
            return XCTFail("同盘分区应折叠到各自首个卷的位置")
        }
        XCTAssertFalse(six.isMixed)
        XCTAssertFalse(sixty.isMixed)
        XCTAssertEqual(six.volumes.map(\.disk), [first.disk, second.disk])
        XCTAssertEqual(six.wholeDiskBytes, 123_060_000_000)
        XCTAssertEqual(six.wholeDiskBytes.map(CapacityText.bytes), "123.06 GB")
        XCTAssertEqual(six.ntfsCapacity?.total, 100)
        XCTAssertEqual(six.ntfsCapacity?.used, 35)
        XCTAssertEqual(sixty.wholeDiskBytes, 256_000_000_000)
        let labels = await MainActor.run { sized.map { CollapsedDiskCard.volumeSize($0) } }
        XCTAssertEqual(labels, ["66.19 GB", "66.19 GB", "—", "56.66 GB", "56.66 GB"])
        XCTAssertNil(sixty.ntfsCapacity)
        XCTAssertTrue(six.isCollapsed)
        XCTAssertTrue(sixty.isCollapsed)
        let expanded = DeviceFleetStatus.cards(in: sized, collapsed: [])
        XCTAssertEqual(expanded.map(\.id), ["disk6", "disk60", single.devicePath])
        guard expanded.count == 3, case .disk(let openSix) = expanded[0],
              case .disk(let openSixty) = expanded[1], case .volume(let standalone) = expanded[2] else {
            return XCTFail("展开后交错的卷仍应归入首个卷所在位置，普通单卷应独立显示")
        }
        XCTAssertFalse(openSix.isCollapsed)
        XCTAssertFalse(openSixty.isCollapsed)
        XCTAssertEqual(openSix.volumes, [sized[0], sized[3]])
        XCTAssertEqual(openSixty.volumes, [sized[1], sized[4]])
        XCTAssertEqual(standalone, sized[2])
    }

    func testCollapsedDiskListsByDensityThenSummarizesOverflow() async {
        let volumes = (2...9).map { trayDevice(disk: "disk6s\($0)", mounted: true, readOnly: false) }
        let listing = await MainActor.run {
            (
                trayTwo: CollapsedDiskCard.listing(Array(volumes.prefix(2)), density: .tray),
                trayFive: CollapsedDiskCard.listing(Array(volumes.prefix(5)), density: .tray),
                windowFive: CollapsedDiskCard.listing(Array(volumes.prefix(5)), density: .full),
                six: CollapsedDiskCard.listing(Array(volumes.prefix(6)), density: .full),
                overflow: CollapsedDiskCard.listing(volumes, density: .tray)
            )
        }
        guard case .names(let trayTwo) = listing.trayTwo else { return XCTFail("tray two") }
        XCTAssertEqual(trayTwo.map(\.count), [2])
        guard case .names(let trayFive) = listing.trayFive else { return XCTFail("tray five") }
        XCTAssertEqual(trayFive.map(\.count), [2, 2, 1])
        guard case .names(let windowFive) = listing.windowFive else { return XCTFail("window five") }
        XCTAssertEqual(windowFive.map(\.count), [4, 1])
        XCTAssertEqual(listing.six, .count(6))
        XCTAssertEqual(listing.overflow, .count(8))
    }

    func testInvalidWholeDiskReportNeverUsesPartitionOrStaleSize() async {
        var first = trayDevice(disk: "disk6s2", mounted: true, readOnly: false)
        first.wholeDiskBytes = 128
        first.capacity = Capacity(total: 66_190_000_000, used: 90_000_000, available: 66_100_000_000)
        let second = trayDevice(disk: "disk6s3", mounted: true, readOnly: true)
        first.partitionBytes = 99
        for response in [diskList("disk60"), diskList("disk6s2"), ""] {
            let sized = await DeviceScanner.withWholeDiskSizes([first, second]) { _ in response }
            XCTAssertTrue(sized.allSatisfy { $0.partitionBytes == nil })
            let labels = await MainActor.run { sized.map { CollapsedDiskCard.volumeSize($0) } }
            XCTAssertEqual(labels, ["66.19 GB", "—"])
            let cards = DeviceFleetStatus.cards(in: sized, collapsed: ["disk6"])
            guard case .disk(let group) = cards.first else { return XCTFail("缺少容量仍应能折叠") }
            XCTAssertNil(group.wholeDiskBytes)
            XCTAssertNil(group.ntfsCapacity)
        }
    }

    private func diskList(_ disk: String, size: Int64 = 123_060_000_000) -> String {
        // 分区表顺序故意与卷列表不同，EFI 不参与 NTFS 用量统计。
        """
        <plist version="1.0"><dict>
        <key>AllDisksAndPartitions</key><array><dict>
        <key>DeviceIdentifier</key><string>\(disk)</string>
        <key>Size</key><integer>\(size)</integer>
        <key>Partitions</key><array>
            <dict><key>DeviceIdentifier</key><string>\(disk)s1</string>
                  <key>Content</key><string>EFI</string><key>Size</key><integer>209715200</integer></dict>
            <dict><key>DeviceIdentifier</key><string>\(disk)s3</string>
                  <key>Size</key><integer>56660000000</integer></dict>
            <dict><key>DeviceIdentifier</key><string>\(disk)s2</string>
                  <key>Size</key><integer>66190000000</integer></dict>
        </array></dict></array>
        </dict></plist>
        """
    }

    private func trayDevice(
        disk: String = "disk1s1",
        mounted: Bool,
        readOnly: Bool
    ) -> NTFSDevice {
        NTFSDevice(
            disk: disk,
            devicePath: "/dev/\(disk)",
            volume: mounted ? "/Volumes/\(disk)" : "",
            volumeName: "Test",
            volumeUuid: nil,
            isReadOnly: readOnly,
            options: "",
            isMounted: mounted,
            isUnmounted: !mounted,
            canFormat: false,
            capacity: nil
        )
    }
}
