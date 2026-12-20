import AppKit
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

    func testMalformedMonologuesPreserveTheEntireQuote() {
        let header = "[!MONOLOGUE] Clip.mp4"
        let body = "\(header)\nRain\n\n—— Roy"
        let invalidNames = ["../Clip.mp4", "dir\\Clip.mp4", "https://example.org/Clip.mp4", "Clip.mov", ".mp4", "a.mp4 b.mp4"]
        let quotes = invalidNames.map { "[!MONOLOGUE] \($0)\nRain\n\n—— Roy" } + [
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

    func testMonologueSearchUsesOnlyLiteralOriginalAndAttribution() {
        let blocks = HelpMarkdownParser.parse("""
        > [!MONOLOGUE] Clip.mp4
        > 💧 **Rain**
        >
        > —— `Rain`
        > [!TRANSLATION] 中文译文
        > 雨滴
        """)
        guard case let .monologue(monologue)? = blocks.first?.content else {
            return XCTFail("Expected a monologue")
        }
        XCTAssertEqual(monologue.translation?.label, "中文译文")
        XCTAssertEqual(monologue.translation?.text, "雨滴")
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("Rain").matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 5, length: 4)),
            HelpSearchMatch(blockID: 0, part: .item(0), range: NSRange(location: 4, length: 4))
        ])
        for query in ["MONOLOGUE", "TRANSLATION", "Clip", "中文译文", "雨滴"] {
            XCTAssertTrue(index.search(query).matches.isEmpty, query)
        }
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
        var navigation = makeGuideNavigation()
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

    func testOutlinePreservesOnlyManuallyExpandedBranchesAcrossJumps() throws {
        var navigation = makeGuideNavigation()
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

    func testOlderJumpCompletionCannotUnlockNewerJump() throws {
        var navigation = makeGuideNavigation()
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

    func testReadingPreferenceTracksOnlyHeadingCrossings() {
        typealias Key = HelpVisibleBlockKey
        let pin = HelpMarkdownIndex.readingPin
        func reading(_ values: Key.Candidate?...) -> Key.Candidate? {
            var result = Key.defaultValue
            for value in values {
                Key.reduce(value: &result) { value }
            }
            return result
        }

        // 长章节的标题可能已离开懒加载窗口，下一节露出时不能提前切换。
        let body = Key.Candidate(headingID: 4)
        XCTAssertEqual(reading(body, Key.heading(6, minY: pin + 1)), body)
        XCTAssertEqual(reading(body, Key.heading(6, minY: pin))?.headingID, 6)
        XCTAssertEqual(reading(Key.heading(4, minY: 40), Key.heading(6, minY: 80))?.headingID, 4)
        XCTAssertNil(reading(Key.heading(4, minY: .nan), Key.heading(6, minY: .infinity)))

        // 屏幕上方仍保留旧标题时，以最后越线的标题为准，章内滚动不改变结果。
        let old = Key.heading(2, minY: -720)
        let current = reading(old, Key.heading(4, minY: pin), body, Key.heading(6, minY: 90))
        XCTAssertEqual(current?.headingID, 4)
        XCTAssertEqual(current, reading(old, Key.heading(4, minY: -20), body, Key.heading(6, minY: 46)))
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
        let pin = HelpMarkdownIndex.readingPin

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

    func testParsesStandaloneMarkdownImagesAndIndexesAltText() {
        let markdown = """
        # Guide

        ![Damaged app](images/1.jpg)

        Continue with text.
        """

        let blocks = HelpMarkdownParser.parse(markdown)

        XCTAssertEqual(blocks.count, 3)
        guard case let .image(name, alt) = blocks[1].content else {
            return XCTFail("Expected an image block")
        }
        XCTAssertEqual(name, "images/1.jpg")
        XCTAssertEqual(alt, "Damaged app")
        XCTAssertEqual(HelpMarkdownIndex.matchingBlockIDs(query: "damaged", in: blocks), [1])
    }

    func testParsesHTMLImagesAndLowercaseCallouts() {
        let markdown = """
        # Guide

        <img width="auto" height="350" alt="Image" src="./7.gif" />

        > [!important]
        > Source notes
        """

        let blocks = HelpMarkdownParser.parse(markdown)

        XCTAssertEqual(blocks.count, 3)
        guard case let .image(name, alt) = blocks[1].content else {
            return XCTFail("Expected an HTML image block")
        }
        XCTAssertEqual(name, "7.gif")
        XCTAssertEqual(alt, "Image")

        guard case let .callout(kind, text) = blocks[2].content else {
            return XCTFail("Expected a lowercase important callout")
        }
        XCTAssertEqual(kind, .important)
        XCTAssertEqual(text, "Source notes")
    }

    func testSymbolTokensAreRenderedOutOfSearchQueries() {
        let blocks = HelpMarkdownParser.parse("""
        - **Navigation**: {sf:puzzlepiece.extension} Dependencies · {sf:circle.fill:green} Green
        """)
        XCTAssertEqual(HelpMarkdownIndex.matchingBlockIDs(query: "Dependencies", in: blocks), [0])
        XCTAssertTrue(HelpMarkdownIndex.matchingBlockIDs(query: "sf:", in: blocks).isEmpty)
        XCTAssertTrue(HelpMarkdownIndex.matchingBlockIDs(query: "puzzlepiece", in: blocks).isEmpty)
        let visible = HelpInlineText.searchableString("{sf:eye} Restore")
        XCTAssertEqual(visible as String, "\u{FFFC} Restore")
    }

    func testInlineSymbolsSitOnTheTextCapHeight() {
        let font = NSFont.systemFont(ofSize: 14)
        let text = NSMutableAttributedString(string: "{sf:externaldrive} 文字")
        HelpInlineText.embedSymbols(in: text, font: font, color: .labelColor)
        var found = false
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            guard let attachment = value as? NSTextAttachment else { return }
            found = true
            XCTAssertLessThanOrEqual(attachment.bounds.height, font.pointSize + 0.5)
            XCTAssertEqual(
                attachment.bounds.origin.y,
                (font.capHeight - attachment.bounds.height) / 2,
                accuracy: 0.01
            )
        }
        XCTAssertTrue(found)
    }

    func testBackgroundIconMatchesSearchTextAndRendersInline() throws {
        let source = "{sf:heart.fill} 支持 · {icon:cyber-eye} 赛博义眼 · {sf:info.circle} 关于"
        let expected = "\u{FFFC} 支持 · \u{FFFC} 赛博义眼 · \u{FFFC} 关于"
        XCTAssertEqual(HelpInlineText.searchableString(source) as String, expected)
        let text = NSMutableAttributedString(attributedString: HelpInlineText.parse(source))
        let font = NSFont.systemFont(ofSize: 14)
        HelpInlineText.embedSymbols(in: text, font: font, color: .labelColor)
        XCTAssertEqual(text.string, expected)
        let index = (expected as NSString).range(of: "\u{FFFC} 赛博义眼").location
        let attachment = try XCTUnwrap(text.attribute(.attachment, at: index, effectiveRange: nil) as? NSTextAttachment)
        XCTAssertEqual(attachment.bounds.width, font.pointSize, accuracy: 0.5)
        XCTAssertEqual(attachment.bounds.height, font.pointSize, accuracy: 0.5)
        let data = try XCTUnwrap(attachment.image?.tiffRepresentation)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: data))
        let hasVisiblePixels = (0..<bitmap.pixelsWide).contains { x in
            (bitmap.colorAt(x: x, y: bitmap.pixelsHigh / 2)?.alphaComponent ?? 0) > 0.5
        }
        XCTAssertTrue(hasVisiblePixels)
    }

    func testOnlyExplicitConsecutiveImagesFormACarousel() throws {
        let blocks = HelpMarkdownParser.parse("""
        Intro
        <!-- carousel -->
        ![RAM](images/yp-1.jpg)
        ![NVMe SSD](images/yp-2.jpg)

        ![WD](images/yp-3.jpg)
        ![More](images/1.jpg)
        <!-- carousel -->
        ![Single](images/2.jpg)
        ## End
        """)
        XCTAssertEqual(blocks.map(\.id), Array(0..<6))
        guard blocks.count == 6,
              case let .carousel(slides) = blocks[1].content,
              case .image(_, "WD") = blocks[2].content,
              case .image(_, "More") = blocks[3].content,
              case .image(_, "Single") = blocks[4].content,
              case .heading(2, "End") = blocks[5].content else {
            return XCTFail("Only the marked pair should be grouped")
        }
        XCTAssertEqual(slides.map { $0.alt }, ["RAM", "NVMe SSD"])
        let match = try XCTUnwrap(HelpSearchIndex(blocks: blocks).search("NVMe").matches.first)
        XCTAssertEqual(match.blockID, 1)
        XCTAssertEqual(match.part, .item(1))
        XCTAssertEqual(match.range, NSRange(location: 0, length: 4))
    }

    func testFlashbackCarouselKeepsSpacedPathsAndSearchTargets() throws {
        let blocks = HelpMarkdownParser.parse("""
        Intro
        <!-- flashback-carousel -->
        ![Emblem](images/cyberpunk2027/2027-02.jpg)
        <img src="images/fixtures/Night City.jpg" alt="Night City" />

        <!-- flashback-carousel -->
        ![Single](images/1.jpg)
        """)
        guard blocks.count == 3,
              case let .flashbackCarousel(slides) = blocks[1].content,
              case .image("images/1.jpg", "Single") = blocks[2].content else {
            return XCTFail("Only the marked pair should use the flashback effect")
        }
        XCTAssertEqual(slides.map(\.name), ["images/cyberpunk2027/2027-02.jpg", "images/fixtures/Night City.jpg"])
        let match = try XCTUnwrap(HelpSearchIndex(blocks: blocks).search("City").matches.first)
        XCTAssertEqual(match.blockID, 1)
        XCTAssertEqual(match.part, .item(1))
        XCTAssertEqual(match.range, NSRange(location: 6, length: 4))
    }

    func testOnlyExplicitConsecutiveImagesFormAnImageRow() {
        let blocks = HelpMarkdownParser.parse("""
        Intro
        <!-- image-row -->
        ![📁 黄衣特写](images/cyberpunk2027/2027-12.gif)
        ![黄衣骑手](images/cyberpunk2027/2027-09.jpg)

        ![Tower](images/gzt-1.jpg)
        ![Alley](images/cyberpunk2027/2027-14.jpg)
        <!-- image-row -->
        ![Single](images/1.jpg)
        <!-- image-row -->

        ## End
        """)
        XCTAssertEqual(blocks.map(\.id), Array(0..<6))
        guard blocks.count == 6,
              case .paragraph("Intro") = blocks[0].content,
              case let .imageRow(slides) = blocks[1].content,
              case .image("images/gzt-1.jpg", "Tower") = blocks[2].content,
              case .image("images/cyberpunk2027/2027-14.jpg", "Alley") = blocks[3].content,
              case .image("images/1.jpg", "Single") = blocks[4].content,
              case .heading(2, "End") = blocks[5].content else {
            return XCTFail("Only the marked pair should form a row")
        }
        XCTAssertEqual(slides.map { $0.name }, ["images/cyberpunk2027/2027-12.gif", "images/cyberpunk2027/2027-09.jpg"])
        XCTAssertEqual(slides.map { $0.alt }, ["📁 黄衣特写", "黄衣骑手"])

        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("黄衣").matches, [
            HelpSearchMatch(blockID: 1, part: .item(0), range: NSRange(location: 3, length: 2)),
            HelpSearchMatch(blockID: 1, part: .item(1), range: NSRange(location: 0, length: 2))
        ])
        XCTAssertEqual(index.search("Single").matches.first?.part, .body)
        XCTAssertTrue(index.search("image-row").matches.isEmpty)
        XCTAssertTrue(index.search("2027-12.gif").matches.isEmpty)
    }

    func testExplicitImageGridGroupsThreeImagesAndIndexesTheirAltText() {
        let blocks = HelpMarkdownParser.parse("""
        <!-- image-grid -->
        ![Tower](images/gzt-1.jpg)
        ![Alley](images/cyberpunk2027/2027-14.jpg)
        ![Street reality](images/cyberpunk2027/2027-16.jpg)
        """)
        guard blocks.count == 1, case let .imageGrid(slides) = blocks[0].content else {
            return XCTFail("The explicit image-grid marker should group all three images")
        }
        XCTAssertEqual(slides.map { $0.name }, [
            "images/gzt-1.jpg", "images/cyberpunk2027/2027-14.jpg", "images/cyberpunk2027/2027-16.jpg"
        ])
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("Street reality").matches, [
            HelpSearchMatch(blockID: 0, part: .item(2), range: NSRange(location: 0, length: 14))
        ])
        XCTAssertTrue(index.search("image-grid").matches.isEmpty)
    }

    func testExplicitImageRowKeepsThreeSlidesAsAnImageRow() {
        let blocks = HelpMarkdownParser.parse("""
        <!-- image-row -->
        ![Tower](images/gzt-1.jpg)
        ![Alley](images/cyberpunk2027/2027-14.jpg)
        ![Street](images/cyberpunk2027/2027-16.jpg)
        """)
        guard blocks.count == 1, case let .imageRow(slides) = blocks[0].content else {
            return XCTFail("An ordinary image-row marker should remain an image row")
        }
        XCTAssertEqual(slides.count, 3)
    }

    func testSingleImageCaptionsStayOnMarkdownAndHTMLImageBlocks() {
        let blocks = HelpMarkdownParser.parse("""
        ![Radio](images/a.jpg)
        <figcaption>Still, 2020</figcaption>
        > [!CHAT-GLITCH] Signal
        <img src="./images/b c.jpg" alt="Film" />
        <figcaption>2026 · [Source](https://example.org/)</figcaption>
        ## End
        """)
        XCTAssertEqual(blocks.map(\.id), [0, 1, 2, 3])
        guard blocks.count == 4, case .image("images/a.jpg", "Radio") = blocks[0].content,
              case let .chat(messages) = blocks[1].content, messages.map(\.role) == [.glitch],
              case .image("images/b c.jpg", "Film") = blocks[2].content,
              case .heading(2, "End") = blocks[3].content else {
            return XCTFail("Captions must preserve image alt text and block order")
        }
        XCTAssertEqual(blocks.map(\.imageCaption), [
            "Still, 2020", nil, "2026 · [Source](https://example.org/)", nil
        ])
    }

    func testOnlyAdjacentCompleteSingleLineCaptionsAreConsumed() {
        let caption = "<figcaption>Text</figcaption>"
        for suffix in ["\n\(caption)", "\(caption) extra", "<figcaption>Text\ncontinued</figcaption>",
                       "<figcaption> </figcaption>", "\(caption)\(caption)"] {
            let blocks = HelpMarkdownParser.parse("![Alt](a.jpg)\n\(suffix)")
            guard blocks.count == 2, case .image = blocks[0].content,
                  case let .paragraph(text) = blocks[1].content else {
                return XCTFail("Expected ordinary paragraph after image: \(suffix)")
            }
            XCTAssertNil(blocks[0].imageCaption)
            XCTAssertEqual(text, suffix.split(separator: "\n").joined(separator: " "))
        }
        let group = HelpMarkdownParser.parse("<!-- image-row -->\n![A](a.jpg)\n![B](b.jpg)\n\(caption)")
        guard group.count == 2, case .imageRow = group[0].content,
              case let .paragraph(text) = group[1].content else { return XCTFail("Expected uncaptioned row") }
        XCTAssertNil(group[0].imageCaption)
        XCTAssertEqual(text, caption)
    }

    func testImageCaptionSearchUsesVisibleUTF16RangesSeparateFromLiteralAlt() {
        let blocks = HelpMarkdownParser.parse("""
        ![**图源**](images/a.jpg)
        <figcaption>📷 [图源](https://example.org/hidden) 2026</figcaption>
        """)
        let index = HelpSearchIndex(blocks: blocks)
        let results = index.search("图源")
        XCTAssertEqual(results.matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 2, length: 2)),
            HelpSearchMatch(blockID: 0, part: .item(0), range: NSRange(location: 3, length: 2))
        ])
        XCTAssertEqual(index.search("2026").matches, [
            HelpSearchMatch(blockID: 0, part: .item(0), range: NSRange(location: 6, length: 4))
        ])
        XCTAssertTrue(index.search("example.org").matches.isEmpty)
        XCTAssertTrue(index.search("figcaption").matches.isEmpty)
        XCTAssertEqual(HelpMarkdownIndex.matchingBlockIDs(query: "图源", in: blocks), [0])
    }

    func testStandaloneHTMLImagePreservesSpacesAndOnlyIndexesAltText() {
        let blocks = HelpMarkdownParser.parse("""
        <img src="images/fixtures/Silverhand portrait.jpg" alt="强尼·银手" />
        """)
        guard blocks.count == 1, case .image("images/fixtures/Silverhand portrait.jpg", "强尼·银手") = blocks[0].content else {
            return XCTFail("Expected a standalone image with its full path")
        }
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("银手").matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 3, length: 2))
        ])
        XCTAssertTrue(index.search("Silverhand").matches.isEmpty)
    }
}
