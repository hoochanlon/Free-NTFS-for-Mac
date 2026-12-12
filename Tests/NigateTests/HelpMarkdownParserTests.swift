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
            HelpMarkdownView(blocks: blocks, activeSearchBlockID: nil)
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

    func testSearchReturnsNoResultsForEmptyOrUnmatchedQueries() {
        let blocks = HelpMarkdownParser.parse("## Setup\n\nPrepare the device.")

        XCTAssertTrue(HelpMarkdownIndex.matchingBlockIDs(query: "   ", in: blocks).isEmpty)
        XCTAssertTrue(HelpMarkdownIndex.matchingBlockIDs(query: "missing", in: blocks).isEmpty)
    }

    func testParsesStandaloneMarkdownImagesAndIndexesAltText() {
        let markdown = """
        # Guide

        ![Damaged app](images/1.png)

        Continue with text.
        """

        let blocks = HelpMarkdownParser.parse(markdown)

        XCTAssertEqual(blocks.count, 3)
        guard case let .image(name, alt) = blocks[1].content else {
            return XCTFail("Expected an image block")
        }
        XCTAssertEqual(name, "images/1.png")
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

    func testLocalizedGuidesShareTheSameHelpImages() {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let expected = Set([
            "1.png", "2.png", "3.png", "4.png", "5.png",
            "6.png", "7.gif", "8.png", "9.png", "10.png",
            "11.png", "12.png", "13.png", "14.png", "15.png",
            "bc-1.png", "bc-2.png", "bc-3.png"
        ])

        for language in [AppLanguage.zhCN, .zhTW, .en, .ja, .de] {
            L10n.apply(language)
            let names = Set(HelpMarkdownParser.parse(L10n.helpMarkdown()).compactMap { block -> String? in
                if case let .image(name, _) = block.content {
                    return URL(fileURLWithPath: name).lastPathComponent
                }
                return nil
            })
            XCTAssertEqual(names, expected, language.rawValue)
        }

        for name in expected {
            let file = URL(fileURLWithPath: name).lastPathComponent
            XCTAssertNotNil(L10n.resource("Help/images/\(file)"), file)
        }
    }
}
