import AppKit
import Combine
import SwiftUI
import XCTest
@testable import Nigate

final class IslandNoticeLayoutTests: XCTestCase {
    @MainActor
    private func expectedSingleLineWidth(_ text: String) throws -> Int {
        let label = Text(verbatim: text).font(Font(RootView.NoticeLayout.font))
        let renderer = ImageRenderer(content: label)
        renderer.scale = 1
        let textWidth = try XCTUnwrap(renderer.cgImage).width
        return textWidth + Int(2 * RootView.NoticeLayout.inset + RootView.NoticeLayout.iconSpace)
    }

    @MainActor
    func testSettledNoticeHasBlackCapsuleWithOrWithoutMotion() async throws {
        let message = IslandNoticeQueue.Message(text: "已取消「修复」", isProgress: false)
        let width = try expectedSingleLineWidth(message.text)
        for reduceMotion in [false, true] {
            let notice = RootView.noticeView(message, reduceMotion: reduceMotion)
                .frame(width: 240, height: 50)
                .background(Color.white)
                .environment(\.colorScheme, .light)
            let renderer = ImageRenderer(content: notice)
            renderer.scale = 1
            let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))

            func brightness(_ x: Int, _ y: Int) throws -> CGFloat {
                let color = try XCTUnwrap(bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
                return color.brightnessComponent
            }

            // 短提示按内容宽度居中，两端内部为黑色，圆角和轮廓外露出浅色背景。
            let left = (bitmap.pixelsWide - width) / 2
            let right = bitmap.pixelsWide - 1 - left
            XCTAssertLessThan(try brightness(left + 6, 25), 0.1)
            XCTAssertLessThan(try brightness(right - 6, 25), 0.1)
            XCTAssertGreaterThan(try brightness(left + 2, 10), 0.7)
            XCTAssertGreaterThan(try brightness(left - 6, 25), 0.7)
            XCTAssertGreaterThan(try brightness(right + 6, 25), 0.7)
        }
    }

    @MainActor
    func testFormattingLinesCenterInSpaceBesideSpinner() async throws {
        typealias Layout = RootView.NoticeLayout
        let message = IslandNoticeQueue.Message(
            text: "整盘格式化中：USB\n请勿拔出设备或中断操作", isProgress: true,
            deviceKey: .init(action: .format, identities: ["disk4"], phase: .progress)
        )
        let frame = RootView.noticeFrame(message, expansion: 1, reduceMotion: true)
            .background(Color.black)
        let renderer = ImageRenderer(content: frame)
        renderer.scale = 1
        let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))

        // 跳过加载图标，分别检查两行白色字形在剩余区域内的左右留白。
        let mid = bitmap.pixelsHigh / 2
        for rows in [0..<mid, mid..<bitmap.pixelsHigh] {
            let columns = try (Int(Layout.inset + Layout.iconSpace)..<bitmap.pixelsWide).filter { x in
                try rows.contains { y in
                    let color = try XCTUnwrap(bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
                    return color.brightnessComponent > 0.5
                }
            }
            let left = try XCTUnwrap(columns.first) - Int(Layout.iconSpace)
            let right = bitmap.pixelsWide - 1 - (try XCTUnwrap(columns.last))
            XCTAssertEqual(right - left, Int(Layout.formatTrailingPadding), accuracy: 3)
        }
    }

    @MainActor
    func testDismissalShrinksOpaqueCapsuleFromBothEnds() async throws {
        let message = IslandNoticeQueue.Message(text: "已取消「修复」", isProgress: false)
        let width = try expectedSingleLineWidth(message.text)
        // 等间隔采样展开度，检查胶囊两端连续向中心收拢，途中不再停住或折返。
        for step in (0...10).reversed() {
            let expansion = CGFloat(step) / 10
            let frame = RootView.noticeFrame(message, expansion: expansion, reduceMotion: false)
                .frame(width: 240, height: 50)
                .background(Color.white)
            let renderer = ImageRenderer(content: frame)
            renderer.scale = 1
            let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
            let black = try (0..<bitmap.pixelsWide).filter { x in
                let color = try XCTUnwrap(bitmap.colorAt(x: x, y: 25)?.usingColorSpace(.sRGB))
                return color.brightnessComponent < 0.1
            }
            guard step > 0 else {
                XCTAssertTrue(black.isEmpty)
                continue
            }
            // 文字和图标随外壳一起缩放，测两端跨度而非黑色像素总数。
            let left = try XCTUnwrap(black.first)
            let right = try XCTUnwrap(black.last)
            XCTAssertEqual(CGFloat(right - left + 1), CGFloat(width) * expansion, accuracy: 3, "展开度 \(expansion)")
            XCTAssertEqual(left + right, bitmap.pixelsWide - 1, accuracy: 2)
        }
    }

    func testVolumeListStartsOnSecondLineAfterColon() {
        let names = "Untitled、Untitled 1、SanDisk、toshiba"
        let title = "正在将 4 个卷从只读转为读写："
        XCTAssertEqual(RootView.NoticeLayout.displayText(title + names), title + "\n" + names)

        let english = "Remounting 4 volumes as read-write: Untitled, Untitled 1, SanDisk, toshiba"
        XCTAssertEqual(RootView.NoticeLayout.displayText(english), english.replacingOccurrences(of: ": ", with: ":\n"))
    }

    func testFormattingKeepsWarningOnItsOwnLineInEveryLanguage() throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        typealias Layout = RootView.NoticeLayout
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            for names in [["toshiba"], ["toshiba", "Backup"]] {
                let kind = BottomProgress.Kind.format(names: names)
                let text = try XCTUnwrap(BottomProgress.islandText(kind, t: L10n.t))
                let detail = try XCTUnwrap(BottomProgress.text(kind, t: L10n.t))
                XCTAssertTrue(detail.contains("GPT") && detail.contains("NTFS"), language.rawValue)
                XCTAssertFalse(text.contains("GPT") || text.contains("NTFS"), language.rawValue)
                let lines = text.components(separatedBy: "\n")
                XCTAssertEqual(lines.count, 2, language.rawValue)
                guard lines.count == 2 else { continue }
                XCTAssertTrue(names.allSatisfy { lines[0].contains($0) }, language.rawValue)
                XCTAssertFalse(lines[1].isEmpty, language.rawValue)
                let width = Layout.width(lines[1]) * Layout.minimumScale
                XCTAssertLessThanOrEqual(width, Layout.maxTextWidth - Layout.formatTrailingPadding, language.rawValue)
            }
        }
    }

    func testShortAndAlreadyFormattedNoticesStayIntact() {
        for text in ["正在挂载：USB", "已取消「重命名」", "正在挂载：\nUntitled、Untitled 1、SanDisk、toshiba、Backup"] {
            XCTAssertEqual(RootView.NoticeLayout.displayText(text), text)
        }
    }

    func testOversizedListKeepsBothLinesAvailableForWrapping() {
        let text = "正在挂载：" + String(repeating: "External Storage、", count: 10)
        XCTAssertEqual(RootView.NoticeLayout.displayText(text), text)
    }
}

final class BottomProgressTests: XCTestCase {
    func testSingleRemountShowsThatName() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemount(session, item("Samsung USB", "/dev/disk4s1"))
        XCTAssertEqual(BottomProgress.kind(session), .remountReadWrite(names: ["Samsung USB"]))
    }

    func testMultipleRemountKeepsOrderAndDedups() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemounts(session, [
            item("Samsung USB", "/dev/disk4s1"),
            item("SanDisk 32G", "/dev/disk5s1"),
            item("Samsung USB", "/dev/disk4s1")
        ])
        XCTAssertEqual(
            BottomProgress.kind(session),
            .remountReadWrite(names: ["Samsung USB", "SanDisk 32G"])
        )

        session = BottomProgress.removingRemount(session, id: "/dev/disk4s1")
        XCTAssertEqual(BottomProgress.kind(session), .remountReadWrite(names: ["SanDisk 32G"]))

        session = BottomProgress.removingRemount(session, id: "/dev/disk5s1")
        XCTAssertNil(BottomProgress.kind(session))
    }

    func testFormatOutranksRemountAndDoesNotClearIt() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemounts(session, [
            item("Samsung USB", "/dev/disk4s1"),
            item("SanDisk 32G", "/dev/disk5s1")
        ])
        session = BottomProgress.insertingFormat(session, id: "/dev/disk6s1", name: "Backup")
        XCTAssertEqual(BottomProgress.kind(session), .format(names: ["Backup"]))

        session = BottomProgress.removingFormat(session, id: "/dev/disk6s1")
        XCTAssertEqual(
            BottomProgress.kind(session),
            .remountReadWrite(names: ["Samsung USB", "SanDisk 32G"])
        )
    }

    func testMultipleFormatsShowEveryDiskAndFallBackToSingularWhenOneRemains() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingFormat(session, id: "/dev/disk4s1", name: "Backup")
        session = BottomProgress.insertingFormat(session, id: "/dev/disk5s1", name: "Archive")
        session = BottomProgress.insertingFormat(session, id: "/dev/disk4s1", name: "Duplicate")

        XCTAssertEqual(BottomProgress.kind(session), .format(names: ["Backup", "Archive"]))
        let many = BottomProgress.text(BottomProgress.kind(session)) { key, params in
            if key == "messages.nameListSeparator" { return "、" }
            if key == "messages.formattingHintMany" {
                return "MANY \(params["count"] ?? "") \(params["names"] ?? "")"
            }
            return key
        }
        XCTAssertEqual(many, "MANY 2 Backup、Archive")

        session = BottomProgress.removingFormat(session, id: "/dev/disk4s1")
        XCTAssertEqual(BottomProgress.kind(session), .format(names: ["Archive"]))
        let one = BottomProgress.text(BottomProgress.kind(session)) { key, params in
            key == "messages.formattingHint" ? "ONE \(params["name"] ?? "")" : key
        }
        XCTAssertEqual(one, "ONE Archive")
    }

    func testDeviceDisappearanceKeepsInFlightFormatHint() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemount(session, item("Other", "/dev/disk8s1"))
        session = BottomProgress.insertingFormat(session, id: "/dev/disk4s2", name: "Backup")
        session = BottomProgress.removingDeviceAfterDisappearance(session, id: "/dev/disk4s1")
        XCTAssertTrue(BottomProgress.isFormatting(session, id: "/dev/disk4s2"))
        XCTAssertTrue(BottomProgress.isFormatting(session, parentDisk: "disk4"))
        XCTAssertEqual(BottomProgress.kind(session), .format(names: ["Backup"]))
        XCTAssertEqual(session.remountRW, [item("Other", "/dev/disk8s1")])

        session = BottomProgress.removingDeviceAfterDisappearance(session, id: "/dev/disk4s2")
        XCTAssertTrue(BottomProgress.isFormatting(session, id: "/dev/disk4s2"))
        XCTAssertTrue(BottomProgress.isFormatting(session, parentDisk: "disk4"))
        XCTAssertEqual(BottomProgress.kind(session), .format(names: ["Backup"]))

        session = BottomProgress.removingFormat(session, id: "/dev/disk4s2")
        XCTAssertEqual(BottomProgress.kind(session), .remountReadWrite(names: ["Other"]))
    }

    func testDeviceDisappearanceClearsCompletedFormatHint() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingFormat(session, id: "/dev/disk4s1", name: "Backup")
        session = BottomProgress.removingFormat(session, id: "/dev/disk4s1")
        session = BottomProgress.removingDeviceAfterDisappearance(session, id: "/dev/disk4s1")
        XCTAssertFalse(BottomProgress.isFormatting(session, id: "/dev/disk4s1"))
        XCTAssertNil(BottomProgress.kind(session))
    }

    func testRemovingUnknownIdIsNoOp() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemount(session, item("Samsung USB", "/dev/disk4s1"))
        session = BottomProgress.removingRemount(session, id: "/dev/disk9s1")
        session = BottomProgress.removingFormat(session, id: "/dev/disk4s1")
        XCTAssertEqual(BottomProgress.kind(session), .remountReadWrite(names: ["Samsung USB"]))
    }

    func testRemountItemsOnlyTakeMountedReadOnly() {
        let readOnly = sample(disk: "disk4s1", name: "Samsung USB", mounted: true, readOnly: true)
        let readWrite = sample(disk: "disk5s1", name: "SanDisk 32G", mounted: true, readOnly: false)
        let unmounted = sample(disk: "disk6s1", name: "Orphan", mounted: false, readOnly: true)
        let items = BottomProgress.remountItems(from: [readOnly, readWrite, unmounted])
        XCTAssertEqual(items.map(\.id), ["/dev/disk4s1"])
        XCTAssertEqual(items.map(\.name), ["Samsung USB"])
    }

    func testDropsRemountHintOnceDeviceIsReadWrite() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemounts(session, [
            item("Samsung USB", "/dev/disk5s1"),
            item("SanDisk 32G", "/dev/disk4s2")
        ])
        let samsungRW = sample(disk: "disk5s1", name: "Samsung USB", mounted: true, readOnly: false)
        let sandiskRO = sample(disk: "disk4s2", name: "SanDisk 32G", mounted: true, readOnly: true)
        session = BottomProgress.droppingFinishedRemounts(session, devices: [samsungRW, sandiskRO])
        XCTAssertEqual(BottomProgress.kind(session), .remountReadWrite(names: ["SanDisk 32G"]))

        let sandiskRW = sample(disk: "disk4s2", name: "SanDisk 32G", mounted: true, readOnly: false)
        session = BottomProgress.droppingFinishedRemounts(session, devices: [samsungRW, sandiskRW])
        XCTAssertNil(BottomProgress.kind(session))
    }

    func testKeepsRemountHintIfCardTemporarilyMissing() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemount(session, item("Samsung USB", "/dev/disk5s1"))
        session = BottomProgress.droppingFinishedRemounts(session, devices: [])
        XCTAssertEqual(BottomProgress.kind(session), .remountReadWrite(names: ["Samsung USB"]))
    }

    func testManyRemountTextJoinsNames() {
        let kind = BottomProgress.Kind.remountReadWrite(names: ["Samsung USB", "SanDisk 32G"])
        let text = BottomProgress.text(kind) { key, params in
            if key == "messages.nameListSeparator" { return "、" }
            if key == "messages.remountingReadWriteMany" {
                return "MANY \(params["count"] ?? "") \(params["names"] ?? "")"
            }
            return key
        }
        XCTAssertEqual(text, "MANY 2 Samsung USB、SanDisk 32G")
    }

    func testDropsRemountWhenPathChangedButNameIsUnique() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemount(session, item("Samsung USB", "/dev/disk5s1"))
        let remounted = sample(disk: "disk9s1", name: "Samsung USB", mounted: true, readOnly: false)
        session = BottomProgress.droppingFinishedRemounts(session, devices: [remounted])
        XCTAssertNil(BottomProgress.kind(session))
    }

    func testKeepsRemountWhenSameNameStillReadOnly() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemount(session, item("Samsung USB", "/dev/disk5s1"))
        let stillRO = sample(disk: "disk9s1", name: "Samsung USB", mounted: true, readOnly: true)
        session = BottomProgress.droppingFinishedRemounts(session, devices: [stillRO])
        XCTAssertEqual(BottomProgress.kind(session), .remountReadWrite(names: ["Samsung USB"]))
    }

    func testDoesNotDropOtherRemountWhenDuplicateNames() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemounts(session, [
            item("新加卷", "/dev/disk8s1"),
            item("新加卷", "/dev/disk8s2")
        ])
        let firstRW = sample(disk: "disk8s1", name: "新加卷", mounted: true, readOnly: false)
        let secondRO = sample(disk: "disk8s2", name: "新加卷", mounted: true, readOnly: true)
        session = BottomProgress.droppingFinishedRemounts(session, devices: [firstRW, secondRO])
        XCTAssertEqual(BottomProgress.kind(session), .remountReadWrite(names: ["新加卷"]))
    }

    func testSingleRestoreShowsThatName() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRestore(session, item("新加卷 1", "/dev/disk5s2"))
        XCTAssertEqual(BottomProgress.kind(session), .restoreReadOnly(names: ["新加卷 1"]))
    }

    func testMultipleRestoreKeepsOrderAndDedups() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRestores(session, [
            item("新加卷 1", "/dev/disk5s2"),
            item("SanDisk 32G", "/dev/disk4s2"),
            item("新加卷 1", "/dev/disk5s2")
        ])
        XCTAssertEqual(
            BottomProgress.kind(session),
            .restoreReadOnly(names: ["新加卷 1", "SanDisk 32G"])
        )

        session = BottomProgress.removingRestore(session, id: "/dev/disk5s2")
        XCTAssertEqual(BottomProgress.kind(session), .restoreReadOnly(names: ["SanDisk 32G"]))

        session = BottomProgress.removingRestore(session, id: "/dev/disk4s2")
        XCTAssertNil(BottomProgress.kind(session))
    }

    func testRemountOutranksRestore() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRestore(session, item("新加卷 1", "/dev/disk5s2"))
        session = BottomProgress.insertingRemount(session, item("SanDisk 32G", "/dev/disk4s2"))
        XCTAssertEqual(BottomProgress.kind(session), .remountReadWrite(names: ["SanDisk 32G"]))

        session = BottomProgress.removingRemount(session, id: "/dev/disk4s2")
        XCTAssertEqual(BottomProgress.kind(session), .restoreReadOnly(names: ["新加卷 1"]))
    }

    func testRestoreItemsOnlyTakeReadWrite() {
        let readOnly = sample(disk: "disk4s1", name: "Samsung USB", mounted: true, readOnly: true)
        let readWrite = sample(disk: "disk5s2", name: "新加卷 1", mounted: true, readOnly: false)
        let unmounted = sample(disk: "disk6s1", name: "Orphan", mounted: false, readOnly: true)
        let items = BottomProgress.restoreItems(from: [readOnly, readWrite, unmounted])
        XCTAssertEqual(items.map(\.id), ["/dev/disk5s2"])
        XCTAssertEqual(items.map(\.name), ["新加卷 1"])
    }

    func testDropsRestoreHintOnceDeviceIsReadOnly() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRestores(session, [
            item("新加卷 1", "/dev/disk5s2"),
            item("SanDisk 32G", "/dev/disk4s2")
        ])
        let restored = sample(disk: "disk5s2", name: "新加卷 1", mounted: true, readOnly: true)
        let stillRW = sample(disk: "disk4s2", name: "SanDisk 32G", mounted: true, readOnly: false)
        session = BottomProgress.droppingFinishedRestores(session, devices: [restored, stillRW])
        XCTAssertEqual(BottomProgress.kind(session), .restoreReadOnly(names: ["SanDisk 32G"]))

        let sandiskRO = sample(disk: "disk4s2", name: "SanDisk 32G", mounted: true, readOnly: true)
        session = BottomProgress.droppingFinishedRestores(session, devices: [restored, sandiskRO])
        XCTAssertNil(BottomProgress.kind(session))
    }

    func testKeepsRestoreHintIfCardTemporarilyMissing() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRestore(session, item("新加卷 1", "/dev/disk5s2"))
        session = BottomProgress.droppingFinishedRestores(session, devices: [])
        XCTAssertEqual(BottomProgress.kind(session), .restoreReadOnly(names: ["新加卷 1"]))
    }

    func testKeepsRestoreHintWhileStillReadWrite() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRestore(session, item("新加卷 1", "/dev/disk5s2"))
        let stillRW = sample(disk: "disk5s2", name: "新加卷 1", mounted: true, readOnly: false)
        session = BottomProgress.droppingFinishedRestores(session, devices: [stillRW])
        XCTAssertEqual(BottomProgress.kind(session), .restoreReadOnly(names: ["新加卷 1"]))
    }

    func testManyRestoreTextJoinsNames() {
        let kind = BottomProgress.Kind.restoreReadOnly(names: ["新加卷 1", "SanDisk 32G"])
        let text = BottomProgress.text(kind) { key, params in
            if key == "messages.nameListSeparator" { return "、" }
            if key == "messages.restoringReadOnlyMany" {
                return "MANY \(params["count"] ?? "") \(params["names"] ?? "")"
            }
            return key
        }
        XCTAssertEqual(text, "MANY 2 新加卷 1、SanDisk 32G")
    }

    func testDoesNotDropOtherRestoreWhenDuplicateNames() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRestores(session, [
            item("新加卷", "/dev/disk5s1"),
            item("新加卷", "/dev/disk5s2")
        ])
        let firstRO = sample(disk: "disk5s1", name: "新加卷", mounted: true, readOnly: true)
        let secondRW = sample(disk: "disk5s2", name: "新加卷", mounted: true, readOnly: false)
        session = BottomProgress.droppingFinishedRestores(session, devices: [firstRO, secondRW])
        XCTAssertEqual(BottomProgress.kind(session), .restoreReadOnly(names: ["新加卷"]))
    }

    func testMountItemsOnlyTakeUnmounted() {
        let readOnly = sample(disk: "disk4s1", name: "Samsung USB", mounted: true, readOnly: true)
        let unmounted = sample(disk: "disk6s1", name: "Orphan", mounted: false, readOnly: true)
        let items = BottomProgress.mountItems(from: [readOnly, unmounted])
        XCTAssertEqual(items.map(\.id), ["/dev/disk6s1"])
        XCTAssertEqual(items.map(\.name), ["Orphan"])
    }

    func testUnmountItemsOnlyTakeMounted() {
        let readOnly = sample(disk: "disk4s1", name: "Samsung USB", mounted: true, readOnly: true)
        let readWrite = sample(disk: "disk5s2", name: "新加卷 1", mounted: true, readOnly: false)
        let unmounted = sample(disk: "disk6s1", name: "Orphan", mounted: false, readOnly: true)
        let items = BottomProgress.unmountItems(from: [readOnly, readWrite, unmounted])
        XCTAssertEqual(items.map(\.id), ["/dev/disk4s1", "/dev/disk5s2"])
        XCTAssertEqual(items.map(\.name), ["Samsung USB", "新加卷 1"])
    }

    func testEjectItemsTakeEveryDevice() {
        let readOnly = sample(disk: "disk4s1", name: "Samsung USB", mounted: true, readOnly: true)
        let unmounted = sample(disk: "disk6s1", name: "Orphan", mounted: false, readOnly: true)
        let items = BottomProgress.ejectItems(from: [readOnly, unmounted])
        XCTAssertEqual(items.map(\.id), ["/dev/disk4s1", "/dev/disk6s1"])
    }

    func testDropsMountHintOnceDeviceIsReadWrite() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingMounts(session, [
            item("Orphan", "/dev/disk6s1"),
            item("Backup", "/dev/disk7s1")
        ])
        let mounted = sample(disk: "disk6s1", name: "Orphan", mounted: true, readOnly: false)
        let stillOff = sample(disk: "disk7s1", name: "Backup", mounted: false, readOnly: true)
        session = BottomProgress.droppingFinishedMounts(session, devices: [mounted, stillOff])
        XCTAssertEqual(BottomProgress.kind(session), .mount(names: ["Backup"]))
    }

    func testKeepsMountHintIfCardTemporarilyMissing() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingMount(session, item("Orphan", "/dev/disk6s1"))
        session = BottomProgress.droppingFinishedMounts(session, devices: [])
        XCTAssertEqual(BottomProgress.kind(session), .mount(names: ["Orphan"]))
    }

    func testDropsUnmountHintOnceDeviceIsUnmounted() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingUnmounts(session, [
            item("Samsung USB", "/dev/disk4s1"),
            item("新加卷 1", "/dev/disk5s2")
        ])
        let unmounted = sample(disk: "disk4s1", name: "Samsung USB", mounted: false, readOnly: true)
        let stillOn = sample(disk: "disk5s2", name: "新加卷 1", mounted: true, readOnly: false)
        session = BottomProgress.droppingFinishedUnmounts(session, devices: [unmounted, stillOn])
        XCTAssertEqual(BottomProgress.kind(session), .unmount(names: ["新加卷 1"]))
    }

    func testKeepsUnmountHintIfCardTemporarilyMissing() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingUnmount(session, item("Samsung USB", "/dev/disk4s1"))
        session = BottomProgress.droppingFinishedUnmounts(session, devices: [])
        XCTAssertEqual(BottomProgress.kind(session), .unmount(names: ["Samsung USB"]))
    }

    func testDropsEjectHintOnceCardLeavesNonEmptyList() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingEjects(session, [
            item("Samsung USB", "/dev/disk4s1"),
            item("新加卷 1", "/dev/disk5s2")
        ])
        let leftover = sample(disk: "disk5s2", name: "新加卷 1", mounted: true, readOnly: false)
        session = BottomProgress.droppingFinishedEjects(session, devices: [leftover])
        XCTAssertEqual(BottomProgress.kind(session), .eject(names: ["新加卷 1"]))
    }

    func testKeepsEjectHintIfListTemporarilyEmpty() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingEject(session, item("Samsung USB", "/dev/disk4s1"))
        session = BottomProgress.droppingFinishedEjects(session, devices: [])
        XCTAssertEqual(BottomProgress.kind(session), .eject(names: ["Samsung USB"]))
    }

    func testEjectOutranksRemount() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingRemount(session, item("Samsung USB", "/dev/disk4s1"))
        session = BottomProgress.insertingEject(session, item("新加卷 1", "/dev/disk5s2"))
        XCTAssertEqual(BottomProgress.kind(session), .eject(names: ["新加卷 1"]))

        session = BottomProgress.removingEject(session, id: "/dev/disk5s2")
        XCTAssertEqual(BottomProgress.kind(session), .remountReadWrite(names: ["Samsung USB"]))
    }

    func testUnmountOutranksMount() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingMount(session, item("Orphan", "/dev/disk6s1"))
        session = BottomProgress.insertingUnmount(session, item("Samsung USB", "/dev/disk4s1"))
        XCTAssertEqual(BottomProgress.kind(session), .unmount(names: ["Samsung USB"]))

        session = BottomProgress.removingUnmount(session, id: "/dev/disk4s1")
        XCTAssertEqual(BottomProgress.kind(session), .mount(names: ["Orphan"]))
    }

    func testManyMountTextJoinsNames() {
        let kind = BottomProgress.Kind.mount(names: ["Orphan", "Backup"])
        let text = BottomProgress.text(kind) { key, params in
            if key == "messages.nameListSeparator" { return "、" }
            if key == "messages.mountingMany" {
                return "MANY \(params["count"] ?? "") \(params["names"] ?? "")"
            }
            return key
        }
        XCTAssertEqual(text, "MANY 2 Orphan、Backup")
    }

    func testDoesNotDropOtherUnmountWhenDuplicateNames() {
        var session = BottomProgress.Session()
        session = BottomProgress.insertingUnmounts(session, [
            item("新加卷", "/dev/disk8s1"),
            item("新加卷", "/dev/disk8s2")
        ])
        let firstOff = sample(disk: "disk8s1", name: "新加卷", mounted: false, readOnly: true)
        let secondOn = sample(disk: "disk8s2", name: "新加卷", mounted: true, readOnly: true)
        session = BottomProgress.droppingFinishedUnmounts(session, devices: [firstOff, secondOn])
        XCTAssertEqual(BottomProgress.kind(session), .unmount(names: ["新加卷"]))
    }

    func testManagedSessionKeepsFormatAcrossDisappearanceAndClearsSeparately() {
        var session = BottomProgressSession()
        let disk = sample(disk: "disk4s1", name: "Backup", mounted: true, readOnly: true)
        XCTAssertFalse(session.begin(.remount, devices: []))
        XCTAssertTrue(session.begin(.remount, devices: [disk]))
        XCTAssertTrue(session.begin(.format, devices: [disk]))
        session.removeDisappearedDevice(id: disk.devicePath)
        XCTAssertTrue(session.isFormatting(parentDisk: "disk4"))
        XCTAssertEqual(session.text(devices: []) { key, _ in key }, "messages.formattingHint")
        session.remove(.format, id: disk.devicePath)
        XCTAssertNil(session.text(devices: []) { key, _ in key })
    }

    func testManagedSessionKeepsOtherDiskAndDropsFinishedEntriesAtPublication() {
        var session = BottomProgressSession()
        let first = sample(disk: "disk4s1", name: "First", mounted: true, readOnly: true)
        let second = sample(disk: "disk5s1", name: "Second", mounted: true, readOnly: true)
        XCTAssertTrue(session.begin(.remount, devices: [first, second]))
        session.remove(.remount, id: first.devicePath)
        XCTAssertEqual(session.text(devices: [first, second]) { _, params in params["name"] ?? "" }, "Second")
        let finished = sample(disk: "disk5s1", name: "Second", mounted: true, readOnly: false)
        XCTAssertNil(session.text(devices: [first, finished]) { key, _ in key })
    }

    private func item(_ name: String, _ id: String) -> BottomProgress.Item {
        BottomProgress.Item(id: id, name: name)
    }

    private func sample(disk: String, name: String, mounted: Bool, readOnly: Bool) -> NTFSDevice {
        NTFSDevice(
            disk: disk,
            devicePath: "/dev/\(disk)",
            volume: mounted ? "/Volumes/\(name)" : "",
            volumeName: name,
            volumeUuid: nil,
            isReadOnly: readOnly,
            options: readOnly ? "read-only" : "local",
            isMounted: mounted,
            isUnmounted: !mounted,
            canFormat: true,
            capacity: nil
        )
    }
}
