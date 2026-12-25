import AppKit
import SwiftUI
import XCTest
@testable import Nigate

@MainActor
final class HelpTextSelectionTests: XCTestCase {
    func testGuideLinksKeepDestinationWithoutHoverText() throws {
        _ = NSApplication.shared
        let destination = try XCTUnwrap(URL(string: "https://example.com/guide"))
        let view = HelpLinkTextView()
        view.textStorage?.setAttributedString(NSAttributedString(string: "指南", attributes: [.link: destination]))
        XCTAssertFalse(view.displaysLinkToolTips)
        XCTAssertNil(view.toolTip)
        XCTAssertEqual(view.textStorage?.attribute(.link, at: 0, effectiveRange: nil) as? URL, destination)
        XCTAssertFalse(NigateTextView(frame: .zero).displaysLinkToolTips)
    }

    private func texts(in view: NSView) -> [HelpLinkTextView] {
        if let text = view as? HelpLinkTextView { return [text] }
        return view.subviews.flatMap { texts(in: $0) }
    }

    func testFootnoteBalancesWrappedCreditsWithoutChangingLinkText() throws {
        _ = NSApplication.shared
        let group = """
        Middle left: poem by [@不世出的作词家](https://example.com/poem)
        Top-left GIF and bottom-right image shared by [@加把劲骑士Z](https://example.com/author)
        [{icon:bilibili} Comments on 《赛博朋克：大卫，你太依赖“使俺胃舒坦”了》 ↗](https://example.com/video)
        [{icon:bilibili} Comments on 《夜之城没有活着的传奇单王》 ↗](https://example.com/short)
        """
        let host = NSHostingView(rootView: HelpFootnoteContent(
            groups: [group], highlights: [HelpTextHighlights()], activeGroup: nil
        ))
        host.setFrameSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        let text = try XCTUnwrap(texts(in: host).first)
        XCTAssertEqual(text.string, HelpInlineText.searchableString(group) as String)
        let layout = try XCTUnwrap(text.layoutManager)
        let container = try XCTUnwrap(text.textContainer)
        layout.ensureLayout(for: container)
        let origin = text.convert(text.textContainerOrigin, to: host).x
        var widths: [CGFloat] = []
        var lines: [String] = []
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, used, _, glyphs, _ in
            // TextKit 的 usedRect 包含英文行尾空格，居中时不计入该空格。
            XCTAssertEqual(origin + used.midX, host.bounds.midX, accuracy: 2)
            widths.append(used.width)
            let range = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            lines.append((text.string as NSString).substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines))
        }
        XCTAssertEqual(lines.count, 6, "只有长署名和长标题链接需要换行")
        guard lines.count == 6 else { return }
        XCTAssertGreaterThan(min(widths[1], widths[2]), max(widths[1], widths[2]) * 0.65)
        XCTAssertEqual(lines[3], "\u{FFFC} Comments on")
        XCTAssertEqual(lines[4], "《赛博朋克：大卫，你太依赖“使俺胃舒坦”了》 ↗")
        XCTAssertEqual(lines[5], "\u{FFFC} Comments on 《夜之城没有活着的传奇单王》 ↗")
    }

    func testFootnoteOnlyHandlesLinksWithoutSelectingText() throws {
        _ = NSApplication.shared
        var opened: [String] = []
        let group = "作者 [@名字](https://example.com/author)\n[{icon:bilibili}视频](https://example.com/video)"
        let host = NSHostingView(rootView: HelpFootnoteContent(
            groups: [group], highlights: [HelpTextHighlights()], activeGroup: nil
        ).environment(\.openURL, OpenURLAction { opened.append($0.absoluteString); return .handled }))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 320, height: 120),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let text = try XCTUnwrap(texts(in: host).first)
        XCTAssertFalse(text.isSelectable)
        let layout = try XCTUnwrap(text.layoutManager)
        let container = try XCTUnwrap(text.textContainer)
        layout.ensureLayout(for: container)

        func point(_ label: String) throws -> NSPoint {
            let range = try XCTUnwrap(text.string.range(of: label), "未找到图文：\(label)")
            let glyphs = layout.glyphRange(forCharacterRange: NSRange(range, in: text.string), actualCharacterRange: nil)
            let rect = layout.boundingRect(forGlyphRange: glyphs, in: container)
            return NSPoint(x: rect.midX + text.textContainerOrigin.x, y: rect.midY + text.textContainerOrigin.y)
        }
        func event(_ type: NSEvent.EventType, _ point: NSPoint) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(with: type, location: text.convert(point, to: nil), modifierFlags: [],
                timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }
        let plain = try point("作")
        XCTAssertNil(text.hitTest(text.convert(plain, to: text.superview)))
        text.selectAll(nil)
        XCTAssertEqual(text.selectedRange().length, 0)
        for label in ["名", "\u{FFFC}", "视"] {
            let link = try point(label)
            XCTAssertTrue(text.hitTest(text.convert(link, to: text.superview)) === text)
            text.mouseDown(with: try event(.leftMouseDown, link))
            text.mouseUp(with: try event(.leftMouseUp, link))
        }
        let icon = try point("\u{FFFC}")
        text.mouseDown(with: try event(.leftMouseDown, icon))
        text.mouseDragged(with: try event(.leftMouseDragged, try point("视")))
        text.mouseUp(with: try event(.leftMouseUp, icon))
        XCTAssertEqual(text.selectedRange().length, 0)
        XCTAssertEqual(opened, ["https://example.com/author", "https://example.com/video", "https://example.com/video"])
    }

    func testDialogLocksGuideTextAndRestoresInteractionOnCancel() throws {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 180),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let selection = HelpTextSelection()
        var opened: URL?
        func guide(locked: Bool) -> some View {
            HelpMarkdownText(source: "正文[链接](#section)", font: .systemFont(ofSize: 14))
                .environment(\.helpSelectionBlock, HelpSelectionBlock(selection: selection, id: 0))
                .environment(\.openURL, OpenURLAction { opened = $0; return .handled })
                .frame(width: 300, height: 40)
                .dialogBackgroundLocked(locked)
        }
        let host = NSHostingView(rootView: guide(locked: false))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let text = try XCTUnwrap(texts(in: host).first)
        let point = NSPoint(x: text.frame.midX, y: text.frame.midY)
        XCTAssertTrue(text.bounds.contains(text.visibleRect))
        XCTAssertTrue(text.hitTest(point) === text)
        XCTAssertTrue(window.makeFirstResponder(text))
        selection.begin(in: text, at: 0)
        text.setSelectedRange(NSRange(location: 0, length: 2))

        host.rootView = guide(locked: true)
        host.layoutSubtreeIfNeeded()
        XCTAssertTrue(texts(in: host).first === text)
        XCTAssertFalse(text.isSelectable)
        XCTAssertFalse(window.firstResponder === text)
        XCTAssertEqual(text.selectedRange().length, 0)
        XCTAssertNil(text.hitTest(point))
        text.clicked(onLink: "#section", at: 2)
        XCTAssertNil(opened)

        host.rootView = guide(locked: false)
        host.layoutSubtreeIfNeeded()
        XCTAssertTrue(text.isSelectable)
        XCTAssertTrue(text.hitTest(point) === text)
        XCTAssertTrue(window.makeFirstResponder(text))
        text.clicked(onLink: "#section", at: 2)
        XCTAssertEqual(opened?.relativeString, "#section")
    }

    func testDragAcrossGuideParagraphs() throws {
        let blocks = HelpMarkdownParser.parse("""
        第一段开头 `disk5`

        中间**加粗**的内容

        最后一段结尾
        """)
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 360),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: ScrollView {
            HelpMarkdownView(blocks: blocks, results: HelpSearchResults(), activeMatch: nil)
        })
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        let views = texts(in: host)
        let first = try XCTUnwrap(views.first { $0.string.hasPrefix("第一") })
        let middle = try XCTUnwrap(views.first { $0.string.hasPrefix("中间") })
        let last = try XCTUnwrap(views.first { $0.string.hasPrefix("最后") })
        func event(_ type: NSEvent.EventType, in view: NSView, x: CGFloat) throws -> NSEvent {
            let point = view.convert(NSPoint(x: x, y: view.bounds.midY), to: nil)
            return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }
        first.mouseDown(with: try event(.leftMouseDown, in: first, x: 0))
        first.mouseDragged(with: try event(.leftMouseDragged, in: last, x: last.bounds.maxX - 1))
        first.mouseUp(with: try event(.leftMouseUp, in: last, x: last.bounds.maxX - 1))
        for view in [first, middle, last] {
            XCTAssertEqual(view.selectedRange(), NSRange(location: 0, length: view.string.utf16.count))
        }
        last.mouseDown(with: try event(.leftMouseDown, in: last, x: 0))
        last.mouseUp(with: try event(.leftMouseUp, in: last, x: 0))
        XCTAssertTrue(views.allSatisfy { $0.selectedRange().length == 0 })
    }

    func testReverseSelectionCopiesInReadingOrderAndShrinksBackToOneParagraph() {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 200),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let selection = HelpTextSelection()
        func paragraph(_ id: Int, _ text: String) -> HelpLinkTextView {
            let view = HelpLinkTextView(frame: NSRect(x: 0, y: 150 - 50 * id, width: 380, height: 30))
            view.string = text
            view.isEditable = false
            view.bindSelection(HelpSelectionBlock(selection: selection, id: id))
            window.contentView?.addSubview(view)
            return view
        }
        let first = paragraph(0, "磁盘")
        let middle = paragraph(1, "分区 disk5")
        let last = paragraph(2, "💾卷标")
        selection.begin(in: last, at: 3)
        selection.extend(to: first.convert(NSPoint(x: 0, y: 10), to: nil))
        XCTAssertEqual(selection.text(for: last), "磁盘\n分区 disk5\n💾卷")
        XCTAssertNil(selection.text(for: first))
        selection.extend(to: last.convert(NSPoint(x: 0, y: 10), to: nil))
        XCTAssertNil(selection.text(for: last))
        XCTAssertEqual(first.selectedRange().length, 0)
        XCTAssertEqual(middle.selectedRange().length, 0)
        XCTAssertEqual(last.selectedRange(), NSRange(location: 0, length: 3))
    }
}
