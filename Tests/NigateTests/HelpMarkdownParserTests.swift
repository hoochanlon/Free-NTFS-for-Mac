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

    func testLocalizedGuidesExposeSearchableContentsHeadings() {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in [AppLanguage.zhCN, .zhTW, .en, .ja, .de] {
            L10n.apply(language)
            let blocks = HelpMarkdownParser.parse(L10n.helpMarkdown())
            let headings = HelpMarkdownIndex.headings(in: blocks)

            XCTAssertFalse(headings.isEmpty, language.rawValue)
            guard let firstHeading = headings.first else { continue }
            XCTAssertTrue(
                HelpMarkdownIndex.matchingBlockIDs(query: firstHeading.title, in: blocks)
                    .contains(firstHeading.blockID),
                language.rawValue
            )

            let outline = HelpMarkdownIndex.outline(in: blocks)
            XCTAssertFalse(outline.isEmpty, language.rawValue)
            XCTAssertNotNil(
                outline.first { node in
                    node.children.count >= 3 && node.children.contains { !$0.children.isEmpty }
                },
                language.rawValue
            )
        }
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

    private func loadGuide(_ language: AppLanguage) throws -> String {
        L10n.apply(language)
        // 用 .system 单独覆盖回退手册，避免只重复测试本机语言的版本。
        if language == .system {
            let url = try XCTUnwrap(L10n.resource("Help/help.md"))
            return try String(contentsOf: url, encoding: .utf8)
        }
        XCTAssertNotNil(L10n.resource("Help/help.\(language.rawValue).md"), language.rawValue)
        return L10n.helpMarkdown()
    }

    func testLocalizedGuidesHaveOneStandaloneGlitchBroadcastAfterRadioImage() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let roles = blocks.flatMap { block -> [HelpChatMessage.Role] in
                guard case let .chat(messages) = block.content else { return [] }
                return messages.map(\.role)
            }
            XCTAssertEqual(roles.filter { $0 == .glitch }.count, 1, language.rawValue)
            XCTAssertTrue(roles.contains(.system), language.rawValue)

            let imageIndex = try XCTUnwrap(blocks.firstIndex { block in
                if case .image("images/cyberninja.jpg", _) = block.content { return true }
                return false
            }, language.rawValue)
            let broadcast = try XCTUnwrap(blocks.dropFirst(imageIndex + 1).first, language.rawValue)
            guard case let .chat(messages) = broadcast.content, messages.count == 1,
                  let message = messages.first, message.role == .glitch else {
                XCTFail("Expected a standalone glitch broadcast after the radio image: \(language.rawValue)")
                continue
            }

            let index = HelpSearchIndex(blocks: blocks)
            XCTAssertTrue(index.search("CHAT-").matches.isEmpty, language.rawValue)
            let text = HelpInlineText.searchableString(message.text) as String
            XCTAssertTrue(index.search(text).matches.contains {
                $0.blockID == broadcast.id && $0.part == .item(message.id)
            }, language.rawValue)
        }
    }

    func testLocalizedGuidesHaveSevenChaptersAndCyberpunkSpecial() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in AppLanguage.allCases {
            let markdown = try loadGuide(language)
            let blocks = HelpMarkdownParser.parse(markdown)
            let outline = HelpMarkdownIndex.outline(in: blocks)
            XCTAssertEqual(outline.count, 8, language.rawValue)
            guard outline.count == 8 else { continue }
            XCTAssertEqual(outline[7].heading.level, 2, language.rawValue)
            let titleSuffix = switch language {
            case .zhCN: "特别篇：赛博朋克 2027"
            case .zhTW: "特別篇：電馭叛客 2027"
            default: "Cyberpunk 2027"
            }
            XCTAssertTrue(outline[7].heading.title.hasSuffix(titleSuffix), language.rawValue)
            XCTAssertEqual(outline[0].children.count, 2, language.rawValue)
            XCTAssertGreaterThanOrEqual(outline[2].children.count, 5, language.rawValue)
            // 第 4 章包括界面图标、托盘图标信号灯和操作进度环。
            XCTAssertEqual(outline[3].children.count, 3, language.rawValue)
            XCTAssertGreaterThanOrEqual(outline[4].children.count, 4, language.rawValue)
            XCTAssertEqual(outline[5].children.count, 2, language.rawValue)
            XCTAssertFalse(outline[6].children.isEmpty, language.rawValue)
            XCTAssertTrue(markdown.contains("disk5s1"), language.rawValue)
            XCTAssertTrue(markdown.contains("ExFAT"), language.rawValue)

            let sections = outline[7].children.map(\.heading)
            XCTAssertEqual(sections.map(\.level), Array(repeating: 3, count: 8), language.rawValue)
            guard sections.count == 8 else { continue }
            if language == .zhCN || language == .system {
                XCTAssertEqual(sections.map(\.title), [
                    "用「赛博义眼」换肤", "夜之城电台（ニガテ）", "现实中的大卫与露西",
                    "等我送完这一单", "大卫的一生", "功绩社会的赛博精神病",
                    "身为复制人的银翼杀手 K", "烈焰燃烧荒坂塔"
                ])
            }
            let skin = blocks[sections[0].blockID..<sections[1].blockID]
            let radio = blocks[(sections[1].blockID + 1)..<sections[2].blockID]
            let outside = blocks[(sections[2].blockID + 1)..<sections[3].blockID]
            let story = blocks[(sections[3].blockID + 1)..<sections[4].blockID]
            let david = blocks[(sections[4].blockID + 1)..<sections[5].blockID]
            let cyberpsychosis = blocks[(sections[5].blockID + 1)..<sections[6].blockID]
            let broadcasts = blocks.compactMap { block -> Int? in
                guard case let .callout(.radio, text) = block.content else { return nil }
                XCTAssertTrue(text.contains("\n\n"), language.rawValue)
                return block.id
            }
            XCTAssertEqual(broadcasts, [sections[1].blockID + 1], language.rawValue)
            XCTAssertFalse(radio.isEmpty, language.rawValue)
            guard case let .paragraph(keywords)? = cyberpsychosis.first?.content, !keywords.isEmpty,
                  let exchange = cyberpsychosis.dropFirst().first,
                  case let .chat(bubbles) = exchange.content,
                  case .image("images/cyberninja.jpg", _)? = cyberpsychosis.dropFirst(2).first?.content,
                  case let .chat(intro)? = cyberpsychosis.dropFirst(3).first?.content,
                  intro.map(\.role) == [.glitch] else {
                XCTFail("Expected keywords, glitch bubbles, the cyberninja image and a separate broadcast: \(language.rawValue)")
                continue
            }
            if language == .zhCN || language == .system {
                XCTAssertTrue(keywords.hasSuffix("无差别，杀杀杀！"), language.rawValue)
            }
            XCTAssertEqual(bubbles.map(\.role), [.glitchLeft, .glitchRight], language.rawValue)
            XCTAssertEqual(bubbles.map(\.id), [0, 1], language.rawValue)
            XCTAssertEqual(bubbles.map(\.text), ["？！@#￥%&×", "@#$%^&*()_+~!"], language.rawValue)
            let bubbleIndex = HelpSearchIndex(blocks: [exchange])
            for bubble in bubbles {
                let matches = bubbleIndex.search(bubble.text).matches
                XCTAssertEqual(matches.map(\.part), [.item(bubble.id)], language.rawValue)
            }
            let finale = blocks[(sections[7].blockID + 1)...]
            for (paragraphs, count) in [
                (outside.dropLast(), 3), (david.dropLast(), 2),
                (cyberpsychosis.dropFirst(4), 3), (finale.dropLast(), 2)
            ] {
                XCTAssertEqual(paragraphs.count, count, language.rawValue)
                XCTAssertTrue(paragraphs.allSatisfy { block in
                    guard case let .paragraph(text) = block.content else { return false }
                    return !text.isEmpty
                }, language.rawValue)
            }
            for (section, names) in [
                (outside, ["images/wmy-1.gif", "images/wmy-2.jpg"]),
                (david, ["images/gzt-1.jpg", "images/sz-1.jpg"])
            ] {
                let row = try XCTUnwrap(section.last, language.rawValue)
                guard case let .imageRow(slides) = row.content else {
                    XCTFail("Expected an image row ending with \(names): \(language.rawValue)")
                    continue
                }
                XCTAssertEqual(slides.map { $0.name }, names, language.rawValue)
                let index = HelpSearchIndex(blocks: [row])
                for (offset, slide) in slides.enumerated() {
                    XCTAssertFalse(slide.alt.isEmpty, language.rawValue)
                    XCTAssertTrue(index.search(slide.alt).matches.contains {
                        $0.blockID == row.id && $0.part == .item(offset)
                    }, language.rawValue)
                }
            }
            guard case let .image("images/Johnny Silverhand.jpg", alt)? = finale.last?.content else {
                XCTFail("Expected a standalone Johnny Silverhand image: \(language.rawValue)")
                continue
            }
            XCTAssertFalse(alt.isEmpty, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(alt, "强尼·银手")
            }
            guard case .image("images/cyberpunk2027.jpg", _)? = skin.last?.content,
                  case let .chat(messages)? = story.first?.content,
                  case let .image("images/sh-1.jpg", skylineAlt)? = story.dropFirst().first?.content,
                  case .image("images/street2027.jpg", _)? = story.last?.content else {
                XCTFail("Expected the skin screenshot, then a chat with skyline and street images: \(language.rawValue)")
                continue
            }
            XCTAssertFalse(skylineAlt.isEmpty, language.rawValue)
            XCTAssertEqual(messages.map(\.role), [.left, .right, .system], language.rawValue)
            XCTAssertTrue(messages.allSatisfy { !$0.text.isEmpty && !$0.text.contains("[!CHAT-") }, language.rawValue)
        }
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

    func testLocalizedGuidesDocumentMixedPartitionsAndIconTokens() {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            let markdown = L10n.helpMarkdown()
            XCTAssertTrue(markdown.contains("{icon:cyber-eye}"), language.rawValue)
            XCTAssertTrue(markdown.contains("disk5s1"), language.rawValue)
            XCTAssertTrue(markdown.contains("ExFAT"), language.rawValue)
            XCTAssertTrue(markdown.contains("{sf:puzzlepiece.extension}"), language.rawValue)
            XCTAssertTrue(markdown.contains("{sf:circle.fill:green}"), language.rawValue)
            XCTAssertTrue(markdown.contains("{sf:circle.fill:red}"), language.rawValue)
            let parsed = HelpMarkdownParser.parse(markdown)
            XCTAssertFalse(
                HelpMarkdownIndex.matchingBlockIDs(query: "disk5s1", in: parsed).isEmpty,
                language.rawValue
            )
        }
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

    func testOnlyExplicitConsecutiveImagesFormAnImageRow() {
        let blocks = HelpMarkdownParser.parse("""
        Intro
        <!-- image-row -->
        ![📁 黄衣特写](images/wmy-1.gif)
        ![黄衣骑手](images/wmy-2.jpg)

        ![Tower](images/gzt-1.jpg)
        ![Alley](images/sz-1.jpg)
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
              case .image("images/sz-1.jpg", "Alley") = blocks[3].content,
              case .image("images/1.jpg", "Single") = blocks[4].content,
              case .heading(2, "End") = blocks[5].content else {
            return XCTFail("Only the marked pair should form a row")
        }
        XCTAssertEqual(slides.map { $0.name }, ["images/wmy-1.gif", "images/wmy-2.jpg"])
        XCTAssertEqual(slides.map { $0.alt }, ["📁 黄衣特写", "黄衣骑手"])

        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("黄衣").matches, [
            HelpSearchMatch(blockID: 1, part: .item(0), range: NSRange(location: 3, length: 2)),
            HelpSearchMatch(blockID: 1, part: .item(1), range: NSRange(location: 0, length: 2))
        ])
        XCTAssertEqual(index.search("Single").matches.first?.part, .body)
        XCTAssertTrue(index.search("image-row").matches.isEmpty)
        XCTAssertTrue(index.search("wmy-1.gif").matches.isEmpty)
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
        <img src="images/Johnny Silverhand.jpg" alt="强尼·银手" />
        """)
        guard blocks.count == 1, case .image("images/Johnny Silverhand.jpg", "强尼·银手") = blocks[0].content else {
            return XCTFail("Expected a standalone image with its full path")
        }
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("银手").matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 3, length: 2))
        ])
        XCTAssertTrue(index.search("Silverhand").matches.isEmpty)
    }

    func testLocalizedGuidesKeepImageCaptionYearsAndSources() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let pinterest = "https://www.pinterest.com/"
        let expected = [
            ("images/cyberninja.jpg", "2077", "2020", "CD Projekt Red"),
            ("images/blade runner 2049.jpg", "2049", "2026", pinterest)
        ]
        XCTAssertEqual(AppLanguage.allCases.count, 12)
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let images = blocks.filter { $0.imageCaption != nil }
            XCTAssertEqual(images.count, expected.count, language.rawValue)
            for (block, (name, title, year, source)) in zip(images, expected) {
                guard case let .image(path, alt) = block.content else {
                    return XCTFail("Expected caption on a single image: \(language.rawValue)")
                }
                XCTAssertEqual(path, name, language.rawValue)
                XCTAssertFalse(alt.isEmpty, language.rawValue)
                let caption = try XCTUnwrap(block.imageCaption, language.rawValue)
                XCTAssertTrue(caption.contains(title), language.rawValue)
                XCTAssertTrue(caption.contains(source == pinterest ? "[\(source)](\(source))" : source), language.rawValue)
                let index = HelpSearchIndex(blocks: [block])
                for query in [year, source] {
                    XCTAssertEqual(index.search(query).matches.map(\.part), [.item(0)], language.rawValue)
                }
            }
        }
    }

    func testLocalizedGuidesShareTheSameHelpImages() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let expected = Set([
            "1.jpg", "2.jpg", "3.jpg", "4.jpg", "5.jpg",
            "6.jpg", "7.gif", "8.jpg", "9.jpg", "10.jpg",
            "11.jpg", "12.jpg", "13.jpg", "14.jpg", "15.jpg",
            "bc-1.jpg", "bc-2.jpg", "bc-3.jpg", "cyberpunk2027.jpg", "street2027.jpg", "sh-1.jpg",
            "yp-1.jpg", "yp-2.jpg", "yp-3.jpg",
            "cyberninja.jpg", "blade runner 2049.jpg",
            "wmy-1.gif", "wmy-2.jpg", "gzt-1.jpg", "sz-1.jpg", "Johnny Silverhand.jpg"
        ])

        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let names = blocks.flatMap { block -> [String] in
                switch block.content {
                case let .image(name, _): return [name]
                case let .carousel(slides), let .imageRow(slides): return slides.map { $0.name }
                default: return []
                }
            }
            XCTAssertEqual(Set(names.map { URL(fileURLWithPath: $0).lastPathComponent }), expected, language.rawValue)
            let chapters = HelpMarkdownIndex.outline(in: blocks)
            let diskChapter = try XCTUnwrap(chapters.dropFirst(2).first)
            let next = try XCTUnwrap(chapters.dropFirst(3).first)
            let diskBlocks = blocks[diskChapter.heading.blockID..<next.heading.blockID]
            let groups = diskBlocks.compactMap { block -> [HelpSlide]? in
                if case let .carousel(slides) = block.content { return slides }
                return nil
            }
            XCTAssertEqual(groups.count, 1, language.rawValue)
            let slides = try XCTUnwrap(groups.first, language.rawValue)
            XCTAssertEqual(slides.map { $0.name }, ["images/yp-1.jpg", "images/yp-2.jpg", "images/yp-3.jpg"], language.rawValue)
            XCTAssertTrue(slides.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            XCTAssertEqual(names.filter { $0 == "images/yp-3.jpg" }.count, 1, language.rawValue)
            for key in ["help.previousImage", "help.nextImage", "help.zoomImage"] {
                XCTAssertNotEqual(L10n.t(key), key, language.rawValue)
            }
        }

        for name in expected {
            let url = try XCTUnwrap(L10n.resource("Help/images/\(name)"), name)
            XCTAssertNotNil(NSImage(contentsOf: url), name)
        }
    }
}
