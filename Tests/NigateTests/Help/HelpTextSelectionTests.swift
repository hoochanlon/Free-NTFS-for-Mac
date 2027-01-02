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

    func testCenteredCaptionWrapsAtLinkAndReflowsWithoutChangingText() throws {
        _ = NSApplication.shared
        let url = try XCTUnwrap(URL(string: "https://example.com/video"))
        let title = "它不是游戏的附庸，而是自己的答案。万字解说《赛博朋克：边缘行者》第一季 ↗"
        for label in ["延伸观看：", "Further viewing: "] {
            let source = "画面来源\(HelpInlineText.footnoteIcon)\n{sf:film} \(label)[{icon:bilibili} \(title)](\(url))"
            let host = NSHostingView(rootView: HelpMarkdownText(
                source: source, font: .systemFont(ofSize: 12), alignment: .center
            ))
            let visible = HelpInlineText.searchableString(source)
            let titleRange = visible.range(of: title)
            for width: CGFloat in [720, 480, 200, 720] {
                host.setFrameSize(NSSize(width: width, height: 200))
                host.layoutSubtreeIfNeeded()
                let text = try XCTUnwrap(texts(in: host).first)
                XCTAssertEqual(text.string, visible as String)
                let layout = try XCTUnwrap(text.layoutManager)
                let container = try XCTUnwrap(text.textContainer)
                layout.ensureLayout(for: container)
                var lines: [String] = []
                layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, used, _, glyphs, _ in
                    let range = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
                    lines.append(visible.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines))
                    XCTAssertEqual(used.midX, width / 2, accuracy: 2)
                }
                XCTAssertEqual(lines.first, "画面来源\u{00A0}\u{FFFC}")
                if width == 720 {
                    XCTAssertEqual(lines.count, 2, "\(lines)")
                } else {
                    XCTAssertEqual(lines.dropFirst().first, "\u{FFFC} \(label)".trimmingCharacters(in: .whitespaces), "\(lines)")
                    if width == 480 {
                        XCTAssertEqual(lines.last, "\u{FFFC} \(title)")
                    } else {
                        XCTAssertGreaterThan(lines.count, 3)
                        XCTAssertFalse(lines.contains("↗") || lines.contains("\u{FFFC}"))
                    }
                }
                for index in [titleRange.location - 2, titleRange.location, NSMaxRange(titleRange) - 1] {
                    XCTAssertEqual(text.textStorage?.attribute(.link, at: index, effectiveRange: nil) as? URL, url)
                }
            }
        }
    }

    func testViewingListAlignsIconsAndWrapsUnderTheTitle() throws {
        _ = NSApplication.shared
        let title = "神秘男子中奖2.2亿，巧合太多，引发全网热议！"
        let source = """
        [{icon:youtube-1} 上岸上岸何处是岸 · YouTube ↗](https://example.com/1)
        [{icon:bilibili} \(title) · Bilibili ↗](https://example.com/2)
        [{icon:bilibili} 又是普通男子中千万大奖，中国彩票为何遭全网嘲讽？ · Bilibili ↗](https://example.com/3)
        """
        let visible = HelpInlineText.searchableString(source)
        let titleRange = visible.range(of: title)
        for label in ["延伸观看", "Zum Weiterschauen"] {
            func list(current: NSRange?) -> HelpRadioViewingList {
                HelpRadioViewingList(
                    blockID: 1, title: label, links: source, titleHighlights: HelpTextHighlights(),
                    linkHighlights: HelpTextHighlights(ranges: [titleRange], current: current)
                )
            }
            let host = NSHostingView(rootView: list(current: nil))
            host.setFrameSize(NSSize(width: 640, height: 360))
            host.layoutSubtreeIfNeeded()
            XCTAssertFalse(texts(in: host).contains { $0.string == visible as String })
            host.rootView = list(current: titleRange)
            for width: CGFloat in [640, 240, 640] {
                host.setFrameSize(NSSize(width: width, height: 360))
                host.layoutSubtreeIfNeeded()
                let text = try XCTUnwrap(texts(in: host).first { $0.string == visible as String })
                let layout = try XCTUnwrap(text.layoutManager)
                let container = try XCTUnwrap(text.textContainer)
                layout.ensureLayout(for: container)
                func x(_ character: Int) -> CGFloat {
                    let glyph = layout.glyphIndexForCharacter(at: character)
                    return layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minX
                        + layout.location(forGlyphAt: glyph).x
                }
                let firstIcon = visible.range(of: "\u{FFFC}").location
                let lastIcon = visible.range(of: "\u{FFFC}", options: .backwards).location
                XCTAssertEqual(x(firstIcon), x(titleRange.location - 2), accuracy: 1)
                XCTAssertEqual(x(firstIcon), x(lastIcon), accuracy: 1)
                let glyphs = layout.glyphRange(forCharacterRange: titleRange, actualCharacterRange: nil)
                var lines = 0
                layout.enumerateLineFragments(forGlyphRange: glyphs) { _, used, _, _, _ in
                    if lines > 0 { XCTAssertEqual(used.minX, x(titleRange.location), accuracy: 1) }
                    lines += 1
                }
                if width == 240 {
                    XCTAssertGreaterThan(lines, 1)
                } else {
                    XCTAssertEqual(lines, 1)
                }
            }
        }
    }

    func testFootnoteRendersItalicTitleWithoutMarkdownDelimiters() throws {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: HelpFootnoteContent(
            groups: ["All anime stills are from *Cyberpunk: Edgerunners*."],
            highlights: [HelpTextHighlights()], activeGroup: nil
        ))
        host.setFrameSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        let text = try XCTUnwrap(texts(in: host).first?.textStorage)
        XCTAssertEqual(text.string, "All anime stills are from Cyberpunk: Edgerunners.")
        let title = try XCTUnwrap(text.string.range(of: "Cyberpunk: Edgerunners"))
        let start = NSRange(title, in: text.string).location
        let titleFont = try XCTUnwrap(text.attribute(.font, at: start, effectiveRange: nil) as? NSFont)
        let bodyFont = try XCTUnwrap(text.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
        XCTAssertTrue(titleFont.fontDescriptor.symbolicTraits.contains(.italic))
        XCTAssertFalse(bodyFont.fontDescriptor.symbolicTraits.contains(.italic))
        XCTAssertEqual(titleFont.pointSize, bodyFont.pointSize)
    }

    func testPoemIntroFollowsLightAndDarkAppearance() throws {
        _ = NSApplication.shared
        let blocks = HelpMarkdownParser.parse("<!-- poem-intro -->\n从挂在脖子上的电子镣铐，<br>到咽进身体里的工业螺丝。")
        let host = NSHostingView(rootView: HelpMarkdownView(blocks: blocks, results: .init(), activeMatch: nil)
            .frame(width: 640, height: 200))
        host.setFrameSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        let text = try XCTUnwrap(texts(in: host).first)
        let ink = try XCTUnwrap(text.textStorage?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor)

        // 切换主题不会重建富文本，同一份前景色应始终与诗歌正文一致。
        for name in [NSAppearance.Name.aqua, .darkAqua, .aqua] {
            let appearance = try XCTUnwrap(NSAppearance(named: name))
            appearance.performAsCurrentDrawingAppearance {
                XCTAssertEqual(ink.usingColorSpace(.sRGB), NSColor.labelColor.usingColorSpace(.sRGB), name.rawValue)
            }
        }
    }

    func testNewsprintKeepsBothParagraphsSelectableAndFitsTheIllustration() throws {
        try requireHelpSpecialPack()
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        for language in [AppLanguage.zhCN, .en] {
            L10n.apply(language)
            let markdown = L10n.helpMarkdown(locale: language.rawValue, includeSpecial: true)
            let blocks = HelpMarkdownParser.parse(markdown)
            let block = try XCTUnwrap(blocks.first { if case .newsprint = $0.content { return true }; return false })
            guard case let .newsprint(paragraphs) = block.content else { return XCTFail(language.rawValue) }
            let card = HelpNewsprint(paragraphs: paragraphs, blockID: block.id,
                                     font: .systemFont(ofSize: 16), highlights: { _ in .init() })
            for width: CGFloat in [740, 360] {
                let host = NSHostingView(rootView: card.frame(width: width))
                host.setFrameSize(host.fittingSize)
                host.layoutSubtreeIfNeeded()
                let views = texts(in: host)
                XCTAssertEqual(views.count, paragraphs.count)
                for paragraph in paragraphs {
                    let text = try XCTUnwrap(views.first { $0.string == paragraph })
                    XCTAssertTrue(text.isSelectable)
                    let frame = text.convert(text.bounds, to: host)
                    XCTAssertEqual(frame.midX, host.bounds.midX, accuracy: 1)
                    XCTAssertEqual(frame.width, min(width, HelpImageLayout.width) - 48, accuracy: 1)
                    let style = try XCTUnwrap(text.textStorage?.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)
                    XCTAssertEqual(style.alignment, .justified)
                    XCTAssertEqual(style.firstLineHeadIndent, language == .zhCN ? 32 : 0)
                    let container = try XCTUnwrap(text.textContainer)
                    let layout = try XCTUnwrap(text.layoutManager)
                    layout.ensureLayout(for: container)
                    XCTAssertLessThanOrEqual(layout.usedRect(for: container).maxY, text.bounds.height + 1)
                }
            }
        }
    }

    func testShatterTitleScalesLikeFlashbackSlidesAndKeepsSelectionCentered() throws {
        try requireHelpSpecialPack()
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            let markdown = L10n.helpMarkdown(locale: language.rawValue, includeSpecial: true)
            let blocks = HelpMarkdownParser.parse(markdown)
            let block = try XCTUnwrap(blocks.first { $0.paragraphEffect == .shatter }, language.rawValue)
            guard case let .paragraph(title) = block.content else { return XCTFail(language.rawValue) }
            let intro = try XCTUnwrap(block.shatterIntro, language.rawValue)
            let view = HelpShatterTitle(source: title, highlights: HelpTextHighlights(), intro: intro)
            for width: CGFloat in [740, 360] {
                let host = NSHostingView(rootView: view.environment(\.controlActiveState, .inactive).frame(width: width))
                host.setFrameSize(host.fittingSize)
                host.layoutSubtreeIfNeeded()
                let text = try XCTUnwrap(texts(in: host).first)
                let panel = text.convert(text.bounds, to: host)
                let expected = min(width, HelpImageLayout.width)
                XCTAssertEqual(panel.width, expected, accuracy: 1)
                XCTAssertEqual(panel.height, expected / 2, accuracy: 1)
                XCTAssertEqual(host.bounds.height, panel.height, accuracy: 1)
                XCTAssertEqual(panel.midX, host.bounds.midX, accuracy: 1)
                let layout = try XCTUnwrap(text.layoutManager)
                let container = try XCTUnwrap(text.textContainer)
                layout.ensureLayout(for: container)
                let used = layout.usedRect(for: container)
                XCTAssertEqual(text.textContainerOrigin.y + used.midY, text.bounds.midY, accuracy: 1)
                XCTAssertLessThanOrEqual(used.height, text.bounds.height)
                let font = try XCTUnwrap(text.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
                XCTAssertGreaterThan(font.pointSize, 30, language.rawValue)
                XCTAssertGreaterThan(used.width, text.bounds.width * 0.8, language.rawValue)
                var lines: [String] = []
                layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, glyphs, _ in
                    // 行尾空格属于原文，但不计入居中时的可见宽度。
                    let range = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
                    let line = (text.string as NSString).substring(with: range)
                    var visible = glyphs
                    if line.hasSuffix(" ") { visible.length -= 1 }
                    let rect = layout.boundingRect(forGlyphRange: visible, in: container)
                    XCTAssertEqual(rect.midX, text.bounds.midX, accuracy: 1, language.rawValue)
                    XCTAssertTrue(text.bounds.contains(rect.offsetBy(dx: 0, dy: text.textContainerOrigin.y)), language.rawValue)
                    lines.append(line)
                }
                XCTAssertEqual(lines.count, 2, "\(language.rawValue): \(lines)")
                XCTAssertEqual(lines.joined(), title, language.rawValue)
                let name = (title as NSString).substring(with: intro.cues[3])
                switch language {
                case .zhCN, .zhTW:
                    XCTAssertEqual(lines, [String(title.dropLast(4)), "泡影之城"])
                case .ja, .ko:
                    XCTAssertTrue(lines.last?.hasPrefix(name) == true, language.rawValue)
                default:
                    XCTAssertTrue(lines.first?.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
                        .hasSuffix(name) == true, language.rawValue)
                }
                XCTAssertTrue(text.isSelectable)
                text.setSelectedRange(NSRange(location: 0, length: title.utf16.count))
                XCTAssertEqual((text.string as NSString).substring(with: text.selectedRange()), title)
            }
        }
    }

    func testParagraphFootnoteUsesInlineIconAsPopoverAnchorAfterWrapping() throws {
        _ = NSApplication.shared
        let title = "📚 在1984的美丽新世界里，我们守着一座动物庄园。"
        let host = NSHostingView(rootView: HelpFootnote(
            title: title, groups: ["《1984》 乔治・奥威尔"], titleHighlights: HelpTextHighlights(),
            highlights: [HelpTextHighlights()], paragraphFont: .systemFont(ofSize: 14)
        ).frame(width: 180))
        host.setFrameSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        let text = try XCTUnwrap(texts(in: host).first)
        XCTAssertTrue(text.isSelectable)
        XCTAssertEqual(text.string, title + "\u{00A0}\u{FFFC}")
        let storage = try XCTUnwrap(text.textStorage)
        let icon = storage.length - 1
        XCTAssertNotNil(storage.attribute(.attachment, at: icon, effectiveRange: nil))
        XCTAssertNil(storage.attribute(.link, at: icon - 1, effectiveRange: nil))
        let link = try XCTUnwrap(storage.attribute(.link, at: icon, effectiveRange: nil))
        XCTAssertNotNil(text.onFootnote)
        var anchor: CGRect?
        text.onFootnote = { anchor = $0 }
        text.openURL = OpenURLAction { _ in XCTFail("The icon should not navigate"); return .discarded }
        text.clicked(onLink: link, at: icon)
        let rect = try XCTUnwrap(anchor)
        XCTAssertGreaterThan(rect.minY, 0)
        XCTAssertGreaterThan(rect.width, 0)
        XCTAssertTrue(text.bounds.intersects(rect))
    }

    func testInlineCaptionOnlyLinksTheFootnoteIconBeforePunctuation() throws {
        _ = NSApplication.shared
        let blocks = HelpMarkdownParser.parse("""
        ![](a.jpg)
        <figcaption>落到普通人身上[^town]，是明天还有没有活干。<br>图：Gemini</figcaption>
        [^town]: 横店
        """)
        let block = try XCTUnwrap(blocks.first)
        let caption = try XCTUnwrap(block.imageCaption)
        let results = HelpSearchIndex(blocks: blocks).search("横店")
        let match = try XCTUnwrap(results.matches.first)
        let host = NSHostingView(rootView: HelpFootnote(
            title: caption, groups: block.footnoteGroups, titleHighlights: HelpTextHighlights(),
            highlights: [results.highlights(blockID: block.id, part: .footnote(0), current: match)]
        ).frame(width: 180))
        host.setFrameSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        let text = try XCTUnwrap(texts(in: host).first)
        XCTAssertTrue(text.isSelectable)
        XCTAssertEqual(text.string, "落到普通人身上\u{00A0}\u{FFFC}，是明天还有没有活干。\n图：Gemini")
        let storage = try XCTUnwrap(text.textStorage)
        let icon = try XCTUnwrap(text.string.firstIndex(of: "\u{FFFC}")).utf16Offset(in: text.string)
        XCTAssertNotNil(storage.attribute(.attachment, at: icon, effectiveRange: nil))
        var range = NSRange()
        let link = try XCTUnwrap(storage.attribute(.link, at: icon, effectiveRange: &range) as? URL)
        XCTAssertEqual(range, NSRange(location: icon, length: 1))
        XCTAssertEqual(link.relativeString, "#footnote")
        let layout = try XCTUnwrap(text.layoutManager)
        XCTAssertNotNil(layout.temporaryAttribute(.backgroundColor, atCharacterIndex: icon, effectiveRange: &range))
        XCTAssertEqual(range, NSRange(location: icon, length: 1))
        XCTAssertNotNil(text.onFootnote)
        var anchor: CGRect?
        text.onFootnote = { anchor = $0 }
        text.clicked(onLink: link, at: icon)
        XCTAssertTrue(text.bounds.intersects(try XCTUnwrap(anchor)))
    }

    func testInlineFootnoteOpensOnFirstClickWithoutSelectingText() throws {
        try checkInlineFootnote(allowSelection: true)
        try checkInlineFootnote(allowSelection: false)
    }

    private func checkInlineFootnote(allowSelection: Bool) throws {
        _ = NSApplication.shared
        let selection = HelpTextSelection()
        var anchors: [CGRect] = []
        let host = NSHostingView(rootView: HelpMarkdownText(
            source: "落到普通人身上\(HelpInlineText.footnoteIcon)，是明天还有没有活干。",
            font: .preferredFont(forTextStyle: .callout), alignment: .center,
            onFootnote: { anchors.append($0) }
        )
        .environment(\.allowsContentTextSelection, allowSelection)
        .environment(\.helpSelectionBlock, HelpSelectionBlock(selection: selection, id: 0)))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 60),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let text = try XCTUnwrap(texts(in: host).first)
        XCTAssertEqual(text.isSelectable, allowSelection)
        XCTAssertEqual(selection.views.contains(text), allowSelection)
        let layout = try XCTUnwrap(text.layoutManager)
        let container = try XCTUnwrap(text.textContainer)
        layout.ensureLayout(for: container)
        let icon = (text.string as NSString).range(of: "\u{FFFC}")
        let glyphs = layout.glyphRange(forCharacterRange: icon, actualCharacterRange: nil)
        let rect = layout.boundingRect(forGlyphRange: glyphs, in: container)
            .offsetBy(dx: text.textContainerOrigin.x, dy: text.textContainerOrigin.y)
        func event(_ type: NSEvent.EventType, x: CGFloat, count: Int = 1) throws -> NSEvent {
            let point = text.convert(NSPoint(x: x, y: rect.midY), to: nil)
            return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: count, pressure: 1))
        }
        let down = try event(.leftMouseDown, x: rect.midX)
        XCTAssertTrue(text.acceptsFirstMouse(for: down))
        text.mouseDown(with: down)
        text.mouseDragged(with: try event(.leftMouseDragged, x: rect.midX + 1))
        text.mouseUp(with: try event(.leftMouseUp, x: rect.maxX - 1))
        XCTAssertEqual(anchors, [rect])

        text.mouseDown(with: try event(.leftMouseDown, x: rect.midX, count: 2))
        text.mouseUp(with: try event(.leftMouseUp, x: rect.midX, count: 2))
        text.mouseDown(with: down)
        text.mouseDragged(with: try event(.leftMouseDragged, x: rect.maxX + 8))
        text.mouseUp(with: try event(.leftMouseUp, x: rect.midX))
        XCTAssertEqual(anchors.count, 1, "连点或拖离图标不应重复触发标注")
        XCTAssertEqual(text.selectedRange().length, 0)
    }

    func testFootnotePlacementKeepsPopoverInsideTextColumn() {
        let viewport = CGRect(x: -260, y: -180, width: 1000, height: 540)
        func edge(_ x: CGFloat) -> Edge {
            let icon = CGRect(x: x, y: 24, width: 14, height: 18)
            return HelpFootnote.placement(icon: icon, size: CGSize(width: 596, height: 44), viewport: viewport).edge
        }
        XCTAssertEqual(edge(73), .trailing)
        XCTAssertEqual(edge(550), .leading)
        XCTAssertEqual(edge(290), .bottom)
        let caption = HelpFootnote.placement(icon: nil, size: CGSize(width: 120, height: 20),
                                             viewport: viewport.offsetBy(dx: 0, dy: -300))
        XCTAssertEqual(caption.edge, .top)
        let narrow = HelpFootnote.placement(icon: nil, size: CGSize(width: 120, height: 20),
                                            viewport: CGRect(x: 0, y: 0, width: 320, height: 540))
        XCTAssertEqual(narrow.width, 320)
        for width: CGFloat in [320, 596, 740] {
            for x in stride(from: CGFloat.zero, through: width - 14, by: 5) {
                let icon = CGRect(x: x, y: 24, width: 14, height: 18)
                let placement = HelpFootnote.placement(
                    icon: icon, size: CGSize(width: width, height: 44), viewport: viewport
                )
                let left: CGFloat
                switch placement.edge {
                case .leading: left = icon.minX - 20 - placement.width
                case .trailing: left = icon.maxX + 20
                default: left = placement.anchor.midX - placement.width / 2
                }
                XCTAssertGreaterThanOrEqual(left, 0)
                XCTAssertLessThanOrEqual(left + placement.width, width)
            }
        }
    }

    func testFootnotePlacementFlipsUpwardAndLimitsPopoverToAvailableHeight() {
        let viewport = CGRect(x: 0, y: 0, width: 600, height: 300)
        let icon = CGRect(x: 293, y: 220, width: 14, height: 18)
        let placement = HelpFootnote.placement(icon: icon, size: viewport.size, viewport: viewport)
        XCTAssertEqual(placement.edge, .top)
        XCTAssertLessThanOrEqual(placement.height + 20, icon.minY - viewport.minY)
        XCTAssertLessThanOrEqual(placement.height, HelpFootnoteContent.maximumHeight)
        XCTAssertGreaterThan(placement.height, 1)
    }

    func testFootnotePlacementLimitsSideHeightAtBothReadingEdges() {
        // 换行后图标在段落左侧，距阅读区上沿或下沿仅 110 点，放不下居中的 260 点高浮窗。
        let size = CGSize(width: 596, height: 44)
        let icon = CGRect(x: 32, y: 24, width: 14, height: 18)
        for distanceFromTop: CGFloat in [110, 430] {
            let viewport = CGRect(x: -260, y: icon.midY - distanceFromTop, width: 900, height: 540)
            let placement = HelpFootnote.placement(icon: icon, size: size, viewport: viewport)
            XCTAssertEqual(placement.edge, .trailing)
            XCTAssertEqual(placement.anchor, icon)
            XCTAssertGreaterThan(placement.height, 0)
            XCTAssertGreaterThan(icon.midY - placement.height / 2, viewport.minY)
            XCTAssertLessThan(icon.midY + placement.height / 2, viewport.maxY)
        }
    }

    func testFootnotePlacementTurnsInwardAtCorners() {
        let size = CGSize(width: 596, height: 44)
        let icon = CGRect(x: 0, y: 24, width: 14, height: 18)
        let top = CGRect(x: -260, y: icon.minY, width: 900, height: 540)
        let bottom = top.offsetBy(dx: 0, dy: icon.height - top.height)
        let down = HelpFootnote.placement(icon: icon, size: size, viewport: top)
        let up = HelpFootnote.placement(icon: icon, size: size, viewport: bottom)
        XCTAssertEqual(down.edge, .bottom)
        XCTAssertEqual(up.edge, .top)
        for placement in [down, up] {
            XCTAssertEqual(placement.anchor.midY, icon.midY)
            XCTAssertGreaterThanOrEqual(placement.anchor.midX - placement.width / 2, 0)
        }
    }

    func testFootnoteBalancesWrappedCreditsWithoutChangingLinkText() throws {
        _ = NSApplication.shared
        let group = """
        Poem by [@不世出的作词家](https://example.com/poem)
        Viewers shared some of the images in the comments on these videos:
        [{icon:bilibili} Comments on 《赛博朋克：大卫，你太依赖“使俺胃舒坦”了》 ↗](https://example.com/video)
        [{icon:bilibili} Comments on 《夜之城没有活着的传奇单王》 ↗](https://example.com/short)
        """
        let host = NSHostingView(rootView: HelpFootnoteContent(
            groups: [group], highlights: [HelpTextHighlights()], activeGroup: nil, availableWidth: 368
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

    func testFootnoteKeepsVideoTitleAndItsLinkIntactAtDifferentWidths() throws {
        _ = NSApplication.shared
        let title = "赛博朋克2077疯狂努力跑外卖摇奶茶一定可以爬上荒坂塔顶层"
        let url = try XCTUnwrap(URL(string: "https://example.com/video"))
        let group = "视频来源：\n[{icon:bilibili} \(title) ↗](\(url.absoluteString))\n其他来源"
        for width: CGFloat in [408, 368, 180] {
            let host = NSHostingView(rootView: HelpFootnoteContent(
                groups: [group], highlights: [HelpTextHighlights()], activeGroup: nil, availableWidth: width
            ))
            host.setFrameSize(host.fittingSize)
            host.layoutSubtreeIfNeeded()
            let text = try XCTUnwrap(texts(in: host).first)
            XCTAssertEqual(text.string, HelpInlineText.searchableString(group) as String)
            let layout = try XCTUnwrap(text.layoutManager)
            let container = try XCTUnwrap(text.textContainer)
            layout.ensureLayout(for: container)
            var lines: [String] = []
            var baselines: [CGFloat] = []
            layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { rect, _, _, glyphs, _ in
                let range = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
                let line = (text.string as NSString).substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines)
                if lines.count > 0, line != "其他来源" {
                    XCTAssertEqual(text.textStorage?.attribute(.link, at: range.location, effectiveRange: nil) as? URL, url)
                }
                lines.append(line)
                baselines.append(rect.minY + layout.location(forGlyphAt: glyphs.location).y)
            }
            let video = lines.dropFirst().dropLast()
            XCTAssertTrue(video.contains { $0.contains("奶茶") }, "\(lines)")
            XCTAssertTrue(video.contains { $0.contains("2077") }, "\(lines)")
            XCTAssertFalse(video.contains("\u{FFFC}") || video.contains("↗"), "\(lines)")
            if width == 408 {
                XCTAssertEqual(video.count, 1, "\(lines)")
            } else if width == 368 {
                XCTAssertEqual(video.count, 2, "\(lines)")
                if baselines.count == 4 {
                    XCTAssertLessThan(baselines[2] - baselines[1], baselines[3] - baselines[2])
                }
            } else {
                XCTAssertGreaterThanOrEqual(video.count, 3, "\(lines)")
            }
        }
    }

    func testLongFootnoteScrollViewReachesPopoverEdgeWithoutCoveringText() throws {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: HelpFootnoteContent(
            groups: [String(repeating: "图文标注内容。", count: 100)], highlights: [HelpTextHighlights()],
            activeGroup: nil, availableHeight: 200
        ))
        XCTAssertEqual(host.fittingSize.height, 200, accuracy: 1)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let text = try XCTUnwrap(texts(in: host).first { $0.enclosingScrollView != nil })
        let scroll = try XCTUnwrap(text.enclosingScrollView)
        let viewport = scroll.convert(scroll.bounds, to: host)
        let content = text.convert(text.bounds, to: host)
        XCTAssertEqual(viewport.maxX, host.bounds.maxX, accuracy: 1)
        XCTAssertEqual(viewport.height, host.bounds.height, accuracy: 1)
        XCTAssertGreaterThan(content.height, viewport.height)
        XCTAssertGreaterThanOrEqual(viewport.maxX - content.maxX, 15)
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

    func testContextMenuKeepsCrossParagraphSelectionAndTargetsFullText() throws {
        _ = NSApplication.shared
        final class MenuWindow: NSWindow {
            var mouseEvent: NSEvent?
            override var currentEvent: NSEvent? { mouseEvent ?? super.currentEvent }
        }
        let window = MenuWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 200),
                                styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let selection = HelpTextSelection()
        func paragraph(_ id: Int, _ string: String) -> HelpLinkTextView {
            let view = HelpLinkTextView(frame: NSRect(x: 0, y: 150 - 50 * id, width: 380, height: 30))
            view.isEditable = false
            view.string = string
            view.bindSelection(HelpSelectionBlock(selection: selection, id: id))
            window.contentView?.addSubview(view)
            return view
        }
        let first = paragraph(0, "开头正文")
        let middle = paragraph(1, "中间一段")
        let last = paragraph(2, "结尾其余")
        func point(_ view: HelpLinkTextView, _ index: Int) throws -> NSPoint {
            let layout = try XCTUnwrap(view.layoutManager)
            let container = try XCTUnwrap(view.textContainer)
            layout.ensureLayout(for: container)
            let glyph = layout.glyphIndexForCharacter(at: index)
            let rect = layout.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
            return view.convert(NSPoint(x: view.textContainerOrigin.x + rect.maxX - 1,
                                        y: view.textContainerOrigin.y + rect.midY), to: nil)
        }
        func menuEvent(_ view: HelpLinkTextView, _ index: Int, control: Bool = false) throws -> NSEvent {
            let event = try XCTUnwrap(NSEvent.mouseEvent(with: control ? .leftMouseDown : .rightMouseDown,
                location: try point(view, index), modifierFlags: control ? [.control] : [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            window.mouseEvent = event
            return event
        }

        for owner in [first, last] {
            XCTAssertTrue(window.makeFirstResponder(owner))
            selection.begin(in: owner, at: 2)
            selection.extend(to: try point(owner === first ? last : first, 1))
            let expected = "正文\n中间一段\n结尾"
            XCTAssertEqual(selection.text(for: owner), expected)
            for (view, index) in [(first, 2), (middle, 1), (last, 1)] {
                let event = try menuEvent(view, index, control: view === middle)
                // 和 AppKit 一样，在调用 menu(for:) 之前尝试将焦点移到点击的段落。
                if view.acceptsFirstResponder { window.makeFirstResponder(view) }
                let menu = try XCTUnwrap(view.menu(for: event))
                menu.update()
                let copy = try XCTUnwrap(menu.items.first { $0.action == #selector(NSTextView.copy(_:)) })
                XCTAssertTrue(copy.isEnabled)
                XCTAssertTrue(copy.target === owner)
                XCTAssertTrue(window.firstResponder === owner)
                XCTAssertEqual(selection.text(for: owner), expected)
                XCTAssertEqual(first.selectedRange(), NSRange(location: 2, length: 2))
                XCTAssertEqual(middle.selectedRange(), NSRange(location: 0, length: 4))
                XCTAssertEqual(last.selectedRange(), NSRange(location: 0, length: 2))
                let source = try XCTUnwrap(view.subviews.compactMap { $0 as? NSTextView }.first)
                XCTAssertEqual((source.string as NSString).substring(with: source.selectedRange()), expected)
            }
            let outside = try menuEvent(owner, owner === first ? 0 : 3)
            _ = owner.menu(for: outside)
            XCTAssertNil(selection.text(for: owner))
            XCTAssertEqual(middle.selectedRange().length, 0)
            window.mouseEvent = nil
        }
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
