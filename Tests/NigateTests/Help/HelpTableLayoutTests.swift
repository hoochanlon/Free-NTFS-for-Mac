import AppKit
import SwiftUI
import XCTest
@testable import Nigate

final class HelpTableLayoutTests: XCTestCase {
    func testColumnsShareAvailableWidthAndOnlyScrollBelowMinimum() {
        let ideal: [CGFloat] = [95, 154, 640]
        let widths = HelpTableColumns.widths(ideal: ideal, available: 620)
        XCTAssertEqual(widths, [95, 154, 371])
        let minimum = HelpTableColumns.minimum
        let narrow = HelpTableColumns.widths(ideal: ideal, available: 3 * minimum - 10)
        XCTAssertEqual(narrow, [minimum, minimum, minimum])
    }

    @MainActor
    func testGuideTablesReflowWhenReadingAreaChanges() throws {
        let blocks = HelpMarkdownParser.parse("""
        | 名称 | 示例 | 含义 |
        | --- | --- | --- |
        | 设备（整盘） | `disk6` | 这里指接入 Mac 的一整块外置磁盘，可以包含多个分区。 |
        | 挂载点 | `/Volumes/Untitled` | 挂载后访问卷内文件的路径。卸载后，卷和文件仍在磁盘上。 |

        | Notation | Meaning |
        | --- | --- |
        | `disk4s1` | The first partition on the drive. |
        | `/dev/disk6 (external, physical)` | This is an external physical disk. The description in parentheses is not part of the device path. |
        """)
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 960),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: ScrollView {
            HelpMarkdownView(blocks: blocks, results: HelpSearchResults(), activeMatch: nil)
        })
        host.sizingOptions = []
        window.contentView = host

        func cells(in view: NSView) -> [NSTextView] {
            if let text = view as? NSTextView { return [text] }
            return view.subviews.flatMap { cells(in: $0) }
        }

        // 先模拟展开、收起 280 点的目录，再缩窄窗口并还原。
        var heights: [CGFloat] = []
        for width: CGFloat in [900, 620, 900, 460, 900] {
            window.setContentSize(NSSize(width: width, height: 960))
            host.layoutSubtreeIfNeeded()
            let texts = cells(in: host)
            XCTAssertEqual(texts.count, 15)
            for text in texts {
                let container = try XCTUnwrap(text.textContainer)
                let layout = try XCTUnwrap(text.layoutManager)
                layout.ensureLayout(for: container)
                let used = layout.usedRect(for: container)
                XCTAssertEqual(container.containerSize.width, text.bounds.width, accuracy: 1, text.string)
                XCTAssertLessThanOrEqual(used.maxX, text.bounds.width + 1, text.string)
                XCTAssertLessThanOrEqual(used.maxY, text.bounds.height + 1, text.string)
                XCTAssertTrue(text.isSelectable)
            }
            func rect(_ prefix: String) throws -> CGRect {
                let cell = try XCTUnwrap(texts.first { $0.string.hasPrefix(prefix) }, prefix)
                return cell.convert(cell.bounds, to: host)
            }
            let first = try rect("这里指")
            let second = try rect("挂载后")
            XCTAssertEqual(try rect("示例").minX, try rect("/Volumes/").minX, accuracy: 1)
            XCTAssertEqual(try rect("含义").minX, first.minX, accuracy: 1)
            XCTAssertEqual(first.minX, second.minX, accuracy: 1)
            XCTAssertFalse(first.intersects(second))
            XCTAssertGreaterThan(first.width, try rect("disk6").width)
            XCTAssertGreaterThan(try rect("Meaning").width, try rect("Notation").width)
            XCTAssertEqual(try rect("Meaning").maxX, first.maxX, accuracy: 1)
            let leftInset = try rect("名称").minX
            let rightInset = host.bounds.maxX - first.maxX
            XCTAssertGreaterThanOrEqual(leftInset, 32)
            XCTAssertEqual(leftInset, rightInset, accuracy: 1, "表格应在正文左右留白之间铺满")
            XCTAssertFalse(try rect("The first partition").intersects(rect("This is an external")))
            XCTAssertEqual(try rect("/dev/disk6").minX, try rect("Notation").minX, accuracy: 1)
            heights.append(first.height)
        }
        XCTAssertGreaterThanOrEqual(heights[1], heights[0])
        XCTAssertEqual(heights[0], heights[2], accuracy: 1)
        XCTAssertGreaterThan(heights[3], heights[0])
        XCTAssertEqual(heights[0], heights[4], accuracy: 1)
    }
}
