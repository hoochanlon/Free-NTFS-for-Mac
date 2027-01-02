import AppKit
import SwiftUI
import XCTest
@testable import Nigate

final class HelpMarkdownParserTests: XCTestCase {
    func testHeadingAnchorsUseVisibleTitleAndResolveEncodedLinks() throws {
        let blocks = HelpMarkdownParser.parse("""
        # 手册
        ## 动态状态指示 <!-- toc: 状态 -->
        ### **Read** `Only`?
        """)
        let anchors = HelpHeadingAnchors(blocks: blocks)
        XCTAssertNil(anchors[0])
        XCTAssertEqual(anchors[1], "#动态状态指示")
        XCTAssertEqual(anchors[2], "#read-only")
        let encoded = try XCTUnwrap("动态状态指示".addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed))
        let match = try XCTUnwrap(anchors.resolve("#" + encoded))
        XCTAssertEqual(match.blockID, 1)
        XCTAssertEqual(match.range, NSRange(location: 0, length: 6))
        XCTAssertTrue(match.isHeadingAnchor)
        XCTAssertEqual(anchors.resolve("  #READ-ONLY\n")?.blockID, 2)
        XCTAssertNil(anchors.resolve("https://example.org/#read-only"))
        XCTAssertNil(anchors.resolve("#missing"))
    }

    func testDuplicateHeadingAnchorsRemainDistinct() {
        let blocks = HelpMarkdownParser.parse("## Setup\n### Setup-1\n正文\n### Setup\n#### Setup")
        let anchors = HelpHeadingAnchors(blocks: blocks)
        XCTAssertEqual(anchors[0], "#setup")
        XCTAssertNil(anchors[2])
        XCTAssertEqual(anchors[3], "#setup-2")
        XCTAssertEqual(anchors.resolve("#setup-3")?.blockID, 4)
    }

    func testPreservesHeadingParagraphAndListStructure() {
        let markdown = """
        # Getting started

        Use **bold text** when it matters
        and wrap lines naturally.

        1. First step
        3. Third step
          - Nested step
        """

        let blocks = HelpMarkdownParser.parse(markdown)

        XCTAssertEqual(blocks.count, 3)
        guard case let .heading(level, title) = blocks[0].content else {
            return XCTFail("Expected a heading block")
        }
        XCTAssertEqual(level, 1)
        XCTAssertEqual(title, "Getting started")

        guard case let .paragraph(paragraph) = blocks[1].content else {
            return XCTFail("Expected a paragraph block")
        }
        XCTAssertEqual(paragraph, "Use **bold text** when it matters and wrap lines naturally.")

        guard case let .list(items) = blocks[2].content else {
            return XCTFail("Expected a list block")
        }
        XCTAssertEqual(items.count, 3)
        XCTAssertEqual(items[0].text, "First step")
        XCTAssertEqual(items[1].text, "Third step")
        XCTAssertEqual(items[2].text, "Nested step")
        XCTAssertEqual(items[2].depth, 1)
        guard case let .numbered(number) = items[1].marker else {
            return XCTFail("Expected a numbered list marker")
        }
        XCTAssertEqual(number, 3)
    }

    func testRevealOnHoverOnlyMarksTheAdjacentSearchableParagraph() {
        let blocks = HelpMarkdownParser.parse("""
        Before
        <!-- reveal-on-hover -->
        **Hidden**
        text

        After
        """)
        guard blocks.count == 3, case .paragraph("Before") = blocks[0].content,
              case .paragraph("**Hidden** text") = blocks[1].content,
              case .paragraph("After") = blocks[2].content else {
            return XCTFail("Expected three paragraphs without the marker")
        }
        XCTAssertEqual(blocks.map(\.revealOnHover), [false, true, false])
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertTrue(index.search("reveal-on-hover").matches.isEmpty)
        XCTAssertEqual(index.search("Hidden text").matches, [
            HelpSearchMatch(blockID: 1, part: .body, range: NSRange(location: 0, length: 11))
        ])
    }

    func testRevealOnHoverDoesNotCrossBlankLinesOrOtherBlocks() {
        for line in ["", "![Alt](a.jpg)", "### Heading", "- Item", "> Quote"] {
            let blocks = HelpMarkdownParser.parse("<!-- reveal-on-hover -->\n\(line)\nAfter\n<!-- reveal-on-hover -->")
            XCTAssertEqual(blocks.count, line.isEmpty ? 1 : 2, line)
            XCTAssertFalse(blocks.contains(where: \.revealOnHover), line)
            guard case .paragraph("After")? = blocks.last?.content else {
                return XCTFail("Expected ordinary paragraph after: \(line)")
            }
        }
    }

    func testRadioCalloutKeepsParagraphsAndSearchOffsets() {
        let blocks = HelpMarkdownParser.parse("""
        > [!RADIO]
        > 📻 早上好！
        >
        > **夜之城**

        > 普通引用
        """)
        guard blocks.count == 2, case let .callout(.radio, text) = blocks[0].content,
              case .callout(.note, _) = blocks[1].content else {
            return XCTFail("Only the marked quote should become a radio card")
        }
        XCTAssertEqual(text, "📻 早上好！\n\n**夜之城**")
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertTrue(index.search("RADIO").matches.isEmpty)
        XCTAssertEqual(index.search("夜之城").matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 9, length: 3))
        ])
    }

    func testRadioBroadcastPlaysThroughLastCharacterBeforeRestoringWaveform() throws {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        var broadcast = HelpRadioBroadcast()
        broadcast.setPlaying(true, at: start)
        // 388 pt 信号栏中保留 56 pt 波形和 12 pt 间距，字幕窗口为 320 pt。
        func frame(_ seconds: Double) -> HelpRadioBroadcast.Frame {
            broadcast.frame(at: start.addingTimeInterval(seconds), width: 388, messageWidth: 800)
        }
        XCTAssertEqual(frame(2.99).waveWidth, 388)
        XCTAssertNil(frame(2.99).messageX)
        XCTAssertNotEqual(frame(3.1).interference, 0)
        XCTAssertEqual(frame(3.425).waveWidth, 222, accuracy: 0.01)
        XCTAssertEqual(frame(3.6).waveWidth, 56, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(frame(3.6).messageX), 320, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(frame(4.6).messageX), 280, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(frame(31.5).messageX), -796, accuracy: 0.01)
        XCTAssertNil(frame(31.7).messageX)
        XCTAssertEqual(frame(31.775).waveWidth, 222, accuracy: 0.01)
        XCTAssertEqual(frame(32).waveWidth, 388)
        XCTAssertEqual(try XCTUnwrap(frame(31.95 + 4.6).messageX), 280, accuracy: 0.01)
    }

    func testRadioBroadcastPausesWithoutSkippingText() throws {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        var broadcast = HelpRadioBroadcast()
        broadcast.setPlaying(true, at: start)
        func position(_ seconds: Double) throws -> CGFloat {
            try XCTUnwrap(broadcast.frame(at: start.addingTimeInterval(seconds), width: 160, messageWidth: 800).messageX)
        }
        let beforePause = try position(10)
        broadcast.setPlaying(false, at: start.addingTimeInterval(10))
        XCTAssertEqual(try position(100), beforePause)
        broadcast.setPlaying(true, at: start.addingTimeInterval(100))
        XCTAssertEqual(try position(101), beforePause - 40, accuracy: 0.01)
    }

    func testMalformedMonologuesPreserveTheEntireQuote() {
        let header = "[!MONOLOGUE]"
        let body = "\(header)\nRain\n\n—— Roy"
        let quotes = [
            "\(header) Clip.mp4\nRain\n\n—— Roy",
            "\(header)\n\n\n—— Roy",
            "\(header)\nRain\nMore\n—— Roy",
            "\(header)\nRain\n\n——",
            "\(body)\n[!TRANSLATION] 中文",
            "\(body)\n[!TRANSLATION]\n雨",
            "\(body)\n[!TRANSLATION] 中文\n",
            "\(body)\n[!TRANSLATION] 中文\n雨\n多余的一行"
        ]
        for quote in quotes {
            let markdown = "> " + quote.replacingOccurrences(of: "\n", with: "\n> ")
            let blocks = HelpMarkdownParser.parse(markdown)
            guard blocks.count == 1, case let .callout(.note, text) = blocks[0].content else {
                return XCTFail("Expected a single ordinary quote for \(quote)")
            }
            XCTAssertEqual(text, quote)
        }
    }

    func testFurtherReadingIsSearchableSeparatelyFromTheClosingParagraph() {
        let blocks = HelpMarkdownParser.parse("""
        结束语。[^source]
        <figcaption>扩展阅读：[{icon:zhihu} 相关讨论 ↗](https://example.org)</figcaption>
        <figcaption>延伸观看：[{icon:bilibili} 相关视频 ↗](https://example.org/video)</figcaption>

        [^source]: 正文出处

        ### 下一章
        """)
        guard blocks.count == 2, case .paragraph("结束语。") = blocks[0].content,
              case .heading = blocks[1].content else {
            return XCTFail("Further reading should stay on the paragraph before the next heading")
        }
        XCTAssertEqual(blocks[0].footnoteGroups, ["正文出处"])
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("结束语").matches.map(\.part), [.body])
        XCTAssertEqual(index.search("相关讨论").matches.map(\.part), [.item(0)])
        XCTAssertEqual(index.search("相关视频").matches.map(\.part), [.item(1)])
        XCTAssertTrue(index.search("example.org").matches.isEmpty)
    }

    func testParagraphFootnoteSharesCreditsWithCaptionAndKeepsBodySearchable() {
        let blocks = HelpMarkdownParser.parse("""
        📚 **引句**？[^books]

        [^books]: 作品一

            作品二 — [作者](https://example.org)

        ![](a.jpg)
        <figcaption>图文来源[^books]</figcaption>

        未定义[^missing]
        """)
        guard blocks.count == 3, case .paragraph("📚 **引句**？") = blocks[0].content,
              case .paragraph("未定义[^missing]") = blocks[2].content else {
            return XCTFail("Only resolved trailing references should be replaced by icons")
        }
        XCTAssertNil(blocks[0].imageCaption)
        XCTAssertEqual(blocks[0].footnoteGroups, ["作品一", "作品二 — [作者](https://example.org)"])
        XCTAssertEqual(blocks[1].footnoteGroups, blocks[0].footnoteGroups)
        XCTAssertTrue(blocks[2].footnoteGroups.isEmpty)
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("引句").matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 3, length: 2))
        ])
        let matches = index.search("作者").matches
        XCTAssertEqual(matches.map(\.blockID), [0, 1])
        XCTAssertEqual(matches.map(\.part), [.footnote(1), .footnote(1)])
        XCTAssertEqual(matches.first?.part.scrollPart, .footnoteTitle)
        XCTAssertTrue(index.search("books").matches.isEmpty)
    }

    func testBlackwallKeepsParagraphAnchorsAndLeavesSurroundingTextOutside() {
        let blocks = HelpMarkdownParser.parse("""
        Source

        > [!BLACKWALL]
        > 💾 **Signal**
        > restored
        >
        > Signal lost
        <figcaption>[Signal](https://example.org) archive</figcaption>

        ### Radio
        """)
        XCTAssertEqual(blocks.count, 3)
        guard case let .blackwall(paragraphs)? = blocks.dropFirst().first?.content else {
            return XCTFail("Expected a single Blackwall card")
        }
        XCTAssertEqual(paragraphs, ["💾 **Signal**\nrestored", "Signal lost"])
        XCTAssertEqual(blocks[1].imageCaption, "[Signal](https://example.org) archive")
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertTrue(index.search("[!BLACKWALL]").matches.isEmpty)
        XCTAssertEqual(index.search("Signal").matches, [
            HelpSearchMatch(blockID: 1, part: .item(0), range: NSRange(location: 3, length: 6)),
            HelpSearchMatch(blockID: 1, part: .item(1), range: NSRange(location: 0, length: 6)),
            HelpSearchMatch(blockID: 1, part: .item(2), range: NSRange(location: 0, length: 6))
        ])
    }

    func testLocalVideoSeparatesProseAndIndexesOnlyItsCaption() {
        let blocks = HelpMarkdownParser.parse("""
        Before
        <video src="cyberpunk2027/videos/Film Clip.mp4" controls preload="metadata"></video>
        <figcaption>Caption<br>Source</figcaption>
        After
        """)
        guard blocks.count == 3, case .paragraph("Before") = blocks[0].content,
              case .video("cyberpunk2027/videos/Film Clip.mp4") = blocks[1].content,
              case .paragraph("After") = blocks[2].content else {
            return XCTFail("Expected an independent video between two paragraphs")
        }
        XCTAssertEqual(blocks[1].imageCaption, "Caption\nSource")
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("Source").matches.map(\.part), [.item(0)])
        XCTAssertTrue(index.search("Film Clip").matches.isEmpty)

        for name in ["../Clip.mp4", "dir\\Clip.mp4", "Clip.mov", ".mp4", "a.mp4 b.mp4", "dir/Clip.mp4"] {
            let tag = "<video src=\"cyberpunk2027/videos/\(name)\"></video>"
            guard case let .paragraph(text)? = HelpMarkdownParser.parse(tag).first?.content else {
                return XCTFail("Expected invalid video to remain text: \(tag)")
            }
            XCTAssertEqual(text, tag)
        }
        let remote = "<video src=\"https://example.org/Clip.mp4\"></video>"
        guard case .paragraph? = HelpMarkdownParser.parse(remote).first?.content else {
            return XCTFail("Remote videos must not mount a player")
        }
    }

    func testMonologueSearchUsesOnlyLiteralOriginalAndAttribution() {
        let blocks = HelpMarkdownParser.parse("""
        > [!MONOLOGUE]
        > 💧 **Rain**
        >
        > —— `Rain`
        > [!TRANSLATION] 中文译文
        > 雨滴<br>落下。
        """)
        guard case let .monologue(monologue)? = blocks.first?.content else {
            return XCTFail("Expected a monologue")
        }
        XCTAssertEqual(monologue.translation?.label, "中文译文")
        XCTAssertEqual(monologue.translation?.text, "雨滴\n落下。")
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("Rain").matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 5, length: 4)),
            HelpSearchMatch(blockID: 0, part: .item(0), range: NSRange(location: 4, length: 4))
        ])
        for query in ["MONOLOGUE", "TRANSLATION", "Clip", "中文译文", "雨滴"] {
            XCTAssertTrue(index.search(query).matches.isEmpty, query)
        }
    }

    func testAuthorNoteKeepsBodyAndDatelineVisibleAndSearchable() {
        let blocks = HelpMarkdownParser.parse("""
        > [!AUTHOR-NOTE]
        > In 2026, this reads like reportage.
        >
        > — December 29, 2026
        """)
        guard case let .authorNote(text, dateline)? = blocks.first?.content else {
            return XCTFail("Expected an author’s note")
        }
        XCTAssertEqual(blocks.count, 1)
        XCTAssertNil(blocks[0].paragraphEffect)
        XCTAssertEqual(text, "In 2026, this reads like reportage.")
        XCTAssertEqual(dateline, "— December 29, 2026")
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertTrue(index.search("AUTHOR-NOTE").matches.isEmpty)
        XCTAssertEqual(index.search("2026").matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 3, length: 4)),
            HelpSearchMatch(blockID: 0, part: .item(0), range: NSRange(location: 15, length: 4))
        ])
    }

    func testIncompleteAuthorNotePreservesTheWholeQuote() {
        let blocks = HelpMarkdownParser.parse("> [!AUTHOR-NOTE]\n> 末句\n> —— 落款")
        guard case let .callout(.note, text)? = blocks.first?.content else {
            return XCTFail("Expected a normal quote without the dateline separator")
        }
        XCTAssertEqual(text, "[!AUTHOR-NOTE]\n末句\n—— 落款")
    }

    func testPoemKeepsLineBreaksAndLiteralSearchRanges() {
        let blocks = HelpMarkdownParser.parse("""
        > [!POEM]
        > 🌕
        > **月亮**
        >
        > —— 《月亮》
        """)
        guard case let .poem(text, attribution)? = blocks.first?.content else {
            return XCTFail("Expected a poem")
        }
        XCTAssertEqual(text, "🌕\n**月亮**")
        XCTAssertEqual(attribution, "—— 《月亮》")
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertTrue(index.search("[!POEM]").matches.isEmpty)
        XCTAssertEqual(index.search("月亮").matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 5, length: 2)),
            HelpSearchMatch(blockID: 0, part: .item(0), range: NSRange(location: 4, length: 2))
        ])
    }

    func testPoemKeepsRefrainIndentationAndIndexesEachStanzaAndNote() throws {
        let blocks = HelpMarkdownParser.parse("""
        > [!POEM]
        > 织机在响
        > 　　我们织！
        >
        > 梭子在飞
        >   我们织！
        >
        > —— 作者
        <figcaption>注：[织工](https://example.org/source)</figcaption>

        下文
        """)
        XCTAssertEqual(blocks.count, 2)
        guard case let .poem(text, _)? = blocks.first?.content else {
            return XCTFail("Expected a poem with two stanzas")
        }
        XCTAssertEqual(text, "织机在响\n　　我们织！\n\n梭子在飞\n  我们织！")
        XCTAssertEqual(HelpBlock.poemStanzas(text).map(\.text), ["织机在响\n我们织！", "梭子在飞\n我们织！"])
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("我们织").matches, [
            HelpSearchMatch(blockID: 0, part: .stanza(0), range: NSRange(location: 5, length: 3)),
            HelpSearchMatch(blockID: 0, part: .stanza(1), range: NSRange(location: 5, length: 3))
        ])
        XCTAssertEqual(index.search("作者").matches.map(\.part), [.item(0)])
        XCTAssertEqual(index.search("织工").matches.map(\.part), [.item(1)])
        XCTAssertTrue(index.search("example.org").matches.isEmpty)
    }

    func testIncompletePoemPreservesTheWholeQuote() {
        let blocks = HelpMarkdownParser.parse("> [!POEM]\n> 月亮\n> —— 作者")
        guard case let .callout(.note, text)? = blocks.first?.content else {
            return XCTFail("Expected a normal quote without the attribution separator")
        }
        XCTAssertEqual(text, "[!POEM]\n月亮\n—— 作者")
    }

    func testParsesCalloutAndTableBlocks() {
        let markdown = """
        > [!WARNING]
        > Keep data backed up.

        | Name | Value |
        | --- | --- |
        | `disk4` | **external** |
        """

        let blocks = HelpMarkdownParser.parse(markdown)

        XCTAssertEqual(blocks.count, 2)
        guard case let .callout(kind, text) = blocks[0].content else {
            return XCTFail("Expected a callout block")
        }
        XCTAssertEqual(kind, .warning)
        XCTAssertEqual(text, "Keep data backed up.")

        guard case let .table(rows) = blocks[1].content else {
            return XCTFail("Expected a table block")
        }
        XCTAssertEqual(rows, [["Name", "Value"], ["`disk4`", "**external**"]])
    }

    private func makeGuideNavigation() -> HelpOutlineNavigation {
        let blocks = HelpMarkdownParser.parse("""
        # 指南
        ## 入门
        ### 关于
        ## 系统准备
        ### 安装
        #### 示例
        ## 特别篇
        ### 大卫的一生
        """)
        return HelpOutlineNavigation(outline: HelpMarkdownIndex.outline(in: blocks))
    }

    func testJumpToSpecialIgnoresIntermediateHeadingsThenResumesFollowing() throws {
        let navigation = makeGuideNavigation()
        let intro = navigation.outline[0], setup = navigation.outline[1], special = navigation.outline[2]
        let install = setup.children[0]
        navigation.follow(intro.children[0].id)
        XCTAssertTrue(navigation.isExpanded(intro.id))

        navigation.jump(to: special.id)
        let request = try XCTUnwrap(navigation.pendingJump)
        navigation.follow(install.children[0].id)
        XCTAssertEqual(navigation.activeHeadingID, special.id)
        XCTAssertTrue(navigation.isExpanded(special.id))
        XCTAssertFalse(navigation.isExpanded(intro.id))
        XCTAssertFalse(navigation.isExpanded(setup.id))
        XCTAssertFalse(navigation.isExpanded(install.id))

        navigation.finishJump(request)
        navigation.follow(install.children[0].id)
        XCTAssertEqual(navigation.activeHeadingID, install.children[0].id)
        XCTAssertTrue(navigation.isExpanded(setup.id))
        XCTAssertTrue(navigation.isExpanded(install.id))
        XCTAssertFalse(navigation.isExpanded(special.id))
    }

    @MainActor
    func testOutlinePreviewStaysLegibleInDarkModeWithLightSystemAppearance() throws {
        // 应用可单独切换夜间模式，不能按 AppKit 当前的浅色外观提前解析文字颜色。
        let system = try XCTUnwrap(NSAppearance(named: .aqua))
        let navigation = makeGuideNavigation()
        let next = navigation.outline[0].children[0]
        for progress: CGFloat in [0, 0.5, 1] {
            navigation.follow(navigation.outline[0].id, preview: .init(headingID: next.id, progress: progress))
            let row = HelpOutlineRow(node: next, depth: 1, navigation: navigation)
                .frame(width: 236)
                .background(Color(white: 0.15))
                .environment(\.colorScheme, .dark)
            var image: CGImage?
            system.performAsCurrentDrawingAppearance {
                let renderer = ImageRenderer(content: row)
                renderer.scale = 2
                image = renderer.cgImage
            }
            let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(image))
            // 跳过左侧竖线，只检查标题笔画，避免强调色自身让测试误通过。
            var lightPixels = 0
            for y in 0..<bitmap.pixelsHigh {
                for x in 80..<bitmap.pixelsWide {
                    guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                    if color.greenComponent > 0.6 { lightPixels += 1 }
                }
            }
            XCTAssertGreaterThan(lightPixels, 20, "预告进度：\(progress)")
        }
    }

    func testOutlinePreviewDoesNotSelectOrExpandNextChapterAndClearsOnJump() throws {
        let navigation = makeGuideNavigation()
        let intro = navigation.outline[0], setup = navigation.outline[1], special = navigation.outline[2]
        let preview = HelpVisibleBlockKey.Preview(headingID: setup.id, progress: 0.5)
        navigation.follow(intro.children[0].id, preview: preview)
        XCTAssertEqual(navigation.activeHeadingID, intro.children[0].id)
        XCTAssertEqual(navigation.preview, preview)
        XCTAssertFalse(navigation.isExpanded(setup.id))

        navigation.jump(to: special.id)
        navigation.follow(intro.children[0].id, preview: preview)
        XCTAssertNil(navigation.preview)
        navigation.finishJump(try XCTUnwrap(navigation.pendingJump))
        navigation.follow(setup.id, preview: preview)
        XCTAssertNil(navigation.preview)
        XCTAssertTrue(navigation.isExpanded(setup.id))
    }

    func testOutlinePreservesOnlyManuallyExpandedBranchesAcrossJumps() throws {
        let navigation = makeGuideNavigation()
        let setup = navigation.outline[1], special = navigation.outline[2]
        let install = setup.children[0]
        navigation.toggle(setup.id)
        navigation.follow(install.children[0].id)
        navigation.jump(to: special.children[0].id)
        navigation.finishJump(try XCTUnwrap(navigation.pendingJump))
        XCTAssertTrue(navigation.isExpanded(setup.id))
        XCTAssertFalse(navigation.isExpanded(install.id))
        XCTAssertTrue(navigation.isExpanded(special.id))

        navigation.toggle(setup.id)
        navigation.toggle(special.id)
        navigation.follow(special.children[0].id)
        XCTAssertFalse(navigation.isExpanded(setup.id))
        XCTAssertFalse(navigation.isExpanded(special.id))
        navigation.jump(to: special.children[0].id)
        XCTAssertTrue(navigation.isExpanded(special.id))
    }

    func testContentsReflowKeepsReadingBlockAndIgnoresIntermediateHeadings() throws {
        let navigation = makeGuideNavigation()
        let setup = navigation.outline[1].id, special = navigation.outline[2].children[0].id
        navigation.follow(special)
        let headings = [special: special, special + 1: special, setup: setup]
        let position = HelpReadingPosition(blockID: special + 1, anchorY: 0.24)
        navigation.preserveReadingPosition(position, headingIDs: headings)
        let collapse = try XCTUnwrap(navigation.pendingJump)
        XCTAssertEqual(collapse.position, position)
        navigation.follow(setup)
        XCTAssertEqual(navigation.activeHeadingID, special)

        let stale = HelpReadingPosition(blockID: setup)
        navigation.preserveReadingPosition(stale, headingIDs: headings)
        let expand = try XCTUnwrap(navigation.pendingJump)
        XCTAssertEqual(expand.position, position)
        navigation.finishJump(collapse)
        XCTAssertEqual(navigation.pendingJump, expand)
        navigation.finishJump(expand)
        navigation.preserveReadingPosition(stale, headingIDs: headings)
        XCTAssertEqual(navigation.pendingJump?.position.blockID, special)
        navigation.jump(to: setup)
        XCTAssertEqual(navigation.pendingJump?.position.blockID, setup)
        XCTAssertEqual(navigation.activeHeadingID, setup)
    }

    func testReadingPositionTracksVisibleBlocksAndProgressInTallCards() throws {
        func block(_ id: Int, top: CGFloat, height: CGFloat) -> HelpReadingPosition? {
            HelpReadingPosition.visible(id, height: height, viewport: CGRect(x: 0, y: -top, width: 596, height: 600))
        }
        var position: HelpReadingPosition?
        HelpReadingPositionKey.reduce(value: &position) { block(1, top: -300, height: 80) }
        XCTAssertNil(position)
        HelpReadingPositionKey.reduce(value: &position) { block(2, top: -30, height: 117) }
        HelpReadingPositionKey.reduce(value: &position) { block(3, top: 100, height: 100) }
        HelpReadingPositionKey.reduce(value: &position) { block(4, top: 213, height: 100) }
        XCTAssertEqual(position, HelpReadingPosition(blockID: 3, anchorY: 0.2))

        // 标题仍在视口顶端时，不要改用后面随栏宽大幅改变高度的卡片来定位。
        position = block(6, top: -0.5, height: 32)
        HelpReadingPositionKey.reduce(value: &position) { block(7, top: 45, height: 39) }
        HelpReadingPositionKey.reduce(value: &position) { block(8, top: 97, height: 500) }
        XCTAssertEqual(position, HelpReadingPosition(blockID: 6))
        let card = try XCTUnwrap(block(5, top: -200, height: 1000))
        XCTAssertEqual(card.anchorY, 0.5)
    }

    func testOlderJumpCompletionCannotUnlockNewerJump() throws {
        let navigation = makeGuideNavigation()
        let setup = navigation.outline[1], special = navigation.outline[2]
        navigation.jump(to: setup.id)
        let first = try XCTUnwrap(navigation.pendingJump)
        navigation.jump(to: special.id)
        let second = try XCTUnwrap(navigation.pendingJump)
        navigation.finishJump(first)
        navigation.follow(setup.children[0].id)
        XCTAssertEqual(navigation.pendingJump, second)
        XCTAssertEqual(navigation.activeHeadingID, special.id)
        XCTAssertFalse(navigation.isExpanded(setup.id))
        navigation.finishJump(second)
        XCTAssertNil(navigation.pendingJump)
    }

    func testParsesExplicitChatRolesAndRestartsIDsForEachGroup() {
        let blocks = HelpMarkdownParser.parse("""
        > [!CHAT-RIGHT] 甲：**收到**！
        > [!CHAT-LEFT]   No speaker here.
        > [!CHAT-SYSTEM] 完了。

        > [!CHAT-LEFT] Next
        """)

        guard blocks.count == 2, case let .chat(first) = blocks[0].content,
              case let .chat(second) = blocks[1].content else {
            return XCTFail("Expected two chat blocks")
        }
        XCTAssertEqual(first.map(\.id), [0, 1, 2])
        XCTAssertEqual(first.map(\.role), [.right, .left, .system])
        XCTAssertEqual(first.map(\.text), ["甲：**收到**！", "No speaker here.", "完了。"])
        XCTAssertEqual(second.map(\.id), [0])
        XCTAssertEqual(second.map(\.text), ["Next"])
    }

    func testOrdinaryAndMalformedChatQuotesPreserveCalloutContent() {
        for body in [
            "大卫：露西，早。\n露西：大卫，早。\n系统：您有消息。",
            "[!CHAT-LEFT] Hello\nPlain quote",
            "[!CHAT-LEFT] Hello\n[!CHAT-UNKNOWN] World",
            "[!CHAT-RIGHT] Hello\n[!CHAT-SYSTEM]"
        ] {
            let quote = "> " + body.replacingOccurrences(of: "\n", with: "\n> ")
            let blocks = HelpMarkdownParser.parse(quote)
            guard blocks.count == 1, case let .callout(kind, text) = blocks[0].content else {
                return XCTFail("Expected a single callout for \(body)")
            }
            XCTAssertEqual(kind, .note)
            XCTAssertEqual(text, body)
        }

        let blocks = HelpMarkdownParser.parse("> [!TIP]\n> [!CHAT-LEFT] Example")
        guard blocks.count == 1, case let .callout(kind, text) = blocks[0].content else {
            return XCTFail("Expected a tip")
        }
        XCTAssertEqual(kind, .tip)
        XCTAssertEqual(text, "[!CHAT-LEFT] Example")
    }

    func testChatCaptionBelongsToTheWholeExchangeAndKeepsFollowingParagraphSeparate() {
        let blocks = HelpMarkdownParser.parse("""
        > [!CHAT-GLITCH-LEFT] 左
        > [!CHAT-GLITCH-RIGHT] 右
        <figcaption>两条对话的标注</figcaption>

        下文
        """)
        guard blocks.count == 2, case let .chat(messages) = blocks[0].content,
              case let .paragraph(body) = blocks[1].content else {
            return XCTFail("Expected one captioned exchange followed by a paragraph")
        }
        XCTAssertEqual(messages.map(\.text), ["左", "右"])
        XCTAssertEqual(blocks[0].imageCaption, "两条对话的标注")
        XCTAssertEqual(body, "下文")
        XCTAssertEqual(HelpSearchIndex(blocks: blocks).search("标注").matches, [
            HelpSearchMatch(blockID: 0, part: .item(2), range: NSRange(location: 5, length: 2))
        ])
    }

    func testChatSearchUsesVisibleUTF16RangesWithinEachMessage() {
        let blocks = HelpMarkdownParser.parse("""
        ## Guide
        > [!CHAT-LEFT] 📁 **卷**
        > [!CHAT-RIGHT] [卷](https://example.org)
        > [!CHAT-SYSTEM] 系统：`卷`
        """)
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("卷").matches, [
            HelpSearchMatch(blockID: 1, part: .item(0), range: NSRange(location: 3, length: 1)),
            HelpSearchMatch(blockID: 1, part: .item(1), range: NSRange(location: 0, length: 1)),
            HelpSearchMatch(blockID: 1, part: .item(2), range: NSRange(location: 3, length: 1))
        ])
        XCTAssertTrue(index.search("CHAT-").matches.isEmpty)
        XCTAssertTrue(index.search("example.org").matches.isEmpty)
    }

    func testOutlineLabelsDoNotChangeVisibleHeadingsOrSearchTargets() throws {
        let blocks = HelpMarkdownParser.parse("""
        ## 认识磁盘：设备、分区、卷与标识符 <!-- toc: 认识磁盘 -->
        ### 选中一个卷，实际会影响谁？ <!-- toc: 操作影响范围 -->
        正文
        """)

        let section = try XCTUnwrap(HelpMarkdownIndex.outline(in: blocks).first)
        let topic = try XCTUnwrap(section.children.first)
        XCTAssertEqual(section.heading.outlineTitle, "认识磁盘")
        XCTAssertEqual(section.heading.title, "认识磁盘：设备、分区、卷与标识符")
        XCTAssertEqual(topic.heading.outlineTitle, "操作影响范围")
        XCTAssertEqual(topic.heading.title, "选中一个卷，实际会影响谁？")
        XCTAssertEqual(topic.id, blocks[1].id)
        XCTAssertEqual(HelpMarkdownIndex.headingID(covering: blocks[2].id, in: blocks), topic.id)
        XCTAssertEqual(HelpMarkdownIndex.matchingBlockIDs(query: topic.heading.title, in: blocks), [topic.id])
        XCTAssertTrue(HelpMarkdownIndex.matchingBlockIDs(query: "操作影响范围", in: blocks).isEmpty)
        XCTAssertTrue(HelpMarkdownIndex.matchingBlockIDs(query: "toc:", in: blocks).isEmpty)
    }

    func testBuildsContentsFromSectionHeadingsUsingBlockIDs() {
        let markdown = """
        # Guide title
        ## Setup
        ### Details
        ## Details
        # Another title
        #### Advanced
        """

        let headings = HelpMarkdownIndex.headings(in: HelpMarkdownParser.parse(markdown))

        XCTAssertEqual(headings.map(\.title), ["Setup", "Details", "Details", "Advanced"])
        XCTAssertEqual(headings.map(\.blockID), [1, 2, 3, 5])
    }

    func testNestsOutlineFromHeadingLevels() {
        let markdown = """
        # Guide
        ## Parent
        ### Child A
        #### Grandchild
        ### Child B
        ## Sibling
        """

        let outline = HelpMarkdownIndex.outline(in: HelpMarkdownParser.parse(markdown))

        XCTAssertEqual(outline.map(\.heading.title), ["Parent", "Sibling"])
        XCTAssertEqual(outline[0].children.map(\.heading.title), ["Child A", "Child B"])
        XCTAssertEqual(outline[0].children[0].children.map(\.heading.title), ["Grandchild"])
        XCTAssertTrue(outline[1].children.isEmpty)
    }

    func testHeadingIDCoversNearestPrecedingSection() {
        let markdown = """
        # Guide
        intro
        ## Parent
        body
        ### Child
        nested
        ## Sibling
        after
        """

        let blocks = HelpMarkdownParser.parse(markdown)
        XCTAssertEqual(HelpMarkdownIndex.headingID(covering: 0, in: blocks), nil)
        XCTAssertEqual(HelpMarkdownIndex.headingID(covering: 1, in: blocks), nil)
        XCTAssertEqual(HelpMarkdownIndex.headingID(covering: 2, in: blocks), 2)
        XCTAssertEqual(HelpMarkdownIndex.headingID(covering: 3, in: blocks), 2)
        XCTAssertEqual(HelpMarkdownIndex.headingID(covering: 4, in: blocks), 4)
        XCTAssertEqual(HelpMarkdownIndex.headingID(covering: 5, in: blocks), 4)
        XCTAssertEqual(HelpMarkdownIndex.headingID(covering: 6, in: blocks), 6)
        XCTAssertEqual(HelpMarkdownIndex.headingID(covering: 7, in: blocks), 6)
    }

    private func reading(_ values: HelpVisibleBlockKey.Candidate?...) -> HelpVisibleBlockKey.Candidate? {
        var result = HelpVisibleBlockKey.defaultValue
        for value in values {
            HelpVisibleBlockKey.reduce(value: &result) { value }
        }
        return result
    }

    func testReadingPreferenceTracksOnlyHeadingCrossings() {
        typealias Key = HelpVisibleBlockKey
        let body = Key.Candidate(headingID: 4)
        func heading(_ id: Int, _ y: CGFloat) -> Key.Candidate? {
            Key.heading(id, minY: y, viewportHeight: 600)
        }

        // 长章节的标题可能已离开懒加载窗口，下一节露出时不能提前切换。
        XCTAssertEqual(reading(body, heading(6, 391)), body)
        XCTAssertEqual(reading(body, heading(6, 181))?.headingID, 4)
        XCTAssertEqual(reading(body, heading(6, 180))?.headingID, 6)
        XCTAssertEqual(reading(heading(4, 410), heading(6, 480))?.headingID, 4)
        XCTAssertNil(reading(heading(4, .nan), heading(6, .infinity)))
        XCTAssertNil(Key.heading(6, minY: 0, viewportHeight: 0))

        // 屏幕上方仍保留旧标题时，以最后越线的标题为准，章内滚动不改变结果。
        let old = heading(2, -720)
        let current = reading(old, heading(4, 180), body, heading(6, 510))
        XCTAssertEqual(current?.headingID, 4)
        XCTAssertEqual(current, reading(old, heading(4, -20), body, heading(6, 420)))
    }

    func testReadingPreviewScalesWithViewportAndOnlyShowsNextHeading() {
        typealias Key = HelpVisibleBlockKey
        for height: CGFloat in [400, 600, 1000] {
            let body = Key.Candidate(headingID: 4)
            func heading(_ id: Int, _ fraction: CGFloat) -> Key.Candidate? {
                Key.heading(id, minY: height * fraction, viewportHeight: height)
            }
            XCTAssertNil(reading(body, heading(6, 0.66))?.preview)
            XCTAssertEqual(reading(body, heading(6, 0.65))?.preview?.progress, 0)
            let halfway = reading(body, heading(6, 0.475), heading(8, 0.55))
            XCTAssertEqual(halfway?.headingID, 4)
            XCTAssertEqual(halfway?.preview, Key.Preview(headingID: 6, progress: 0.5))
            let switched = reading(body, heading(6, 0.30), heading(8, 0.475))
            XCTAssertEqual(switched?.headingID, 6)
            XCTAssertEqual(switched?.preview?.headingID, 8)
            XCTAssertNil(reading(body, heading(6, 0.23))?.preview)
        }
    }

    func testReadingLineAvoidsFlickerWhenScrollingBack() {
        typealias Key = HelpVisibleBlockKey
        let body = Key.Candidate(headingID: 4)
        func current(_ y: CGFloat, active: Bool) -> Key.Candidate? {
            reading(body, Key.heading(6, minY: y, viewportHeight: 600, isActive: active))
        }
        XCTAssertEqual(current(181, active: false)?.headingID, 4)
        XCTAssertEqual(current(180, active: false)?.headingID, 6)
        XCTAssertEqual(current(185, active: true)?.headingID, 6)
        XCTAssertEqual(current(187, active: true)?.headingID, 4)
        XCTAssertEqual(current(187, active: true)?.preview?.headingID, 6)
    }

    func testReadingAtBottomSelectsShortLastSectionAndClearsPreview() {
        typealias Key = HelpVisibleBlockKey
        let body = Key.Candidate(headingID: 4)
        let last = Key.heading(6, minY: 350, viewportHeight: 600)
        func end(_ offset: CGFloat, height: CGFloat = 1600) -> Key.Candidate? {
            Key.documentEnd(6, height: height, viewport: CGRect(x: 0, y: offset, width: 800, height: 600))
        }
        XCTAssertEqual(reading(body, last, end(990))?.headingID, 4)
        XCTAssertEqual(reading(body, last, end(1000))?.headingID, 6)
        XCTAssertNil(reading(body, last, end(1000))?.preview)
        XCTAssertNil(end(0, height: 500))
    }

    func testHeadingIDUsesReadingLineNotHighestVisibleBlock() {
        let markdown = """
        # Guide
        intro
        ## Parent
        body
        ### Child
        nested
        ## Sibling
        after
        """
        let blocks = HelpMarkdownParser.parse(markdown)
        let pin = HelpMarkdownIndex.readingPin(for: 100)

        XCTAssertEqual(HelpMarkdownIndex.readingBlockID(in: [2: -720, 3: -480, 4: -8, 5: 90], pin: pin), 4)
        XCTAssertEqual(
            HelpMarkdownIndex.headingID(covering: [2: -720, 3: -480, 4: -8, 5: 90], pin: pin, in: blocks),
            4
        )

        XCTAssertEqual(
            HelpMarkdownIndex.headingID(covering: [4: -40, 5: 20, 6: 80], pin: pin, in: blocks),
            4
        )

        XCTAssertEqual(
            HelpMarkdownIndex.headingID(covering: [5: -30, 6: 10, 7: 70], pin: pin, in: blocks),
            6
        )

        XCTAssertEqual(
            HelpMarkdownIndex.headingID(covering: [0: 40, 1: 90], pin: pin, in: blocks),
            nil
        )
        XCTAssertEqual(
            HelpMarkdownIndex.headingID(covering: [2: 40, 3: 90], pin: pin, in: blocks),
            2
        )
    }

    func testSearchesAcrossParagraphsListsCalloutsTablesAndCode() {
        let markdown = """
        # Guide

        This paragraph spans
        multiple lines with Needle inside.

        - List needle

        > [!NOTE]
        > Needle in a callout

        | Label | Value |
        | --- | --- |
        | Needle | Found |

        ```text
        Needle in code
        ```
        """

        let blocks = HelpMarkdownParser.parse(markdown)

        XCTAssertEqual(
            HelpMarkdownIndex.matchingBlockIDs(query: "needle", in: blocks),
            [1, 2, 3, 4, 5]
        )
        XCTAssertEqual(
            HelpMarkdownIndex.matchingBlockIDs(query: "multiple lines with needle", in: blocks),
            [1]
        )
    }

    func testFindUsesVisibleTextAndUTF16Ranges() {
        let blocks = HelpMarkdownParser.parse("📁 [Café](https://example.org/cafe) 与 **CAFE**，`cafe`。")
        let index = HelpSearchIndex(blocks: blocks)
        let results = index.search(" cafe ")
        XCTAssertEqual(results.matches.count, 3)
        XCTAssertTrue(index.search("example.org").matches.isEmpty)
        XCTAssertTrue(index.search("   ").matches.isEmpty)
        let text = "📁 Café 与 CAFE，cafe。" as NSString
        XCTAssertEqual(results.matches.map { text.substring(with: $0.range) }, ["Café", "CAFE", "cafe"])
        XCTAssertEqual(HelpMarkdownIndex.matchingBlockIDs(query: "cafe", in: blocks), [0])
    }

    func testFindDistinguishesListItemsCellsAndRepeatedWords() {
        let blocks = HelpMarkdownParser.parse("""
        - 卷与卷
        - 卷

        | 设备 | 卷 |
        | --- | --- |
        | 卷 | 卷 |

        ```text
        卷
        ```
        """)
        let results = HelpSearchIndex(blocks: blocks).search("卷")
        XCTAssertEqual(results.matches.map(\.part), [
            .item(0), .item(0), .item(1), .cell(0, 1), .cell(1, 0), .cell(1, 1), .body
        ])
        let current = results.matches.dropFirst().first
        let first = results.highlights(blockID: 0, part: .item(0), current: current)
        XCTAssertEqual(first.ranges.count, 2)
        XCTAssertEqual(first.current, NSRange(location: 2, length: 1))
        XCTAssertNil(results.highlights(blockID: 0, part: .item(1), current: current).current)
    }

    func testSearchReturnsNoResultsForEmptyOrUnmatchedQueries() {
        let blocks = HelpMarkdownParser.parse("## Setup\n\nPrepare the device.")

        XCTAssertTrue(HelpMarkdownIndex.matchingBlockIDs(query: "   ", in: blocks).isEmpty)
        XCTAssertTrue(HelpMarkdownIndex.matchingBlockIDs(query: "missing", in: blocks).isEmpty)
    }
}
