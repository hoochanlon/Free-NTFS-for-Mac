import AppKit
import SwiftUI
import XCTest
@testable import Nigate

extension HelpMarkdownParserTests {
    func testIconLegendSearchUsesVisibleLabelsAndKeepsOrdinaryLists() throws {
        let blocks = HelpMarkdownParser.parse("""
        图标说明
        <!-- icon-grid -->
        - {sf:gearshape} 设置
        - {icon:cyber-eye} **赛博**义眼

        <!-- status-legend -->
        - {sf:circle.fill:green} 绿：已挂载的卷都可读写
        - {sf:circle.fill:red} Red: missing dependency

        - {sf:gearshape} 普通列表

        <!-- icon-grid -->
        - {sf:gearshape} 设置
        - 没有图标
        """)
        XCTAssertEqual(blocks.count, 5)
        guard blocks.count == 5, case let .list(ordinary) = blocks[3].content,
              case let .list(fallback) = blocks[4].content else { return XCTFail("Expected regular lists") }
        XCTAssertEqual(ordinary.map(\.text), ["{sf:gearshape} 普通列表"])
        XCTAssertEqual(fallback.map(\.text), ["{sf:gearshape} 设置", "没有图标"])
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertTrue(index.search("icon-grid").matches.isEmpty)
        XCTAssertTrue(index.search("cyber-eye").matches.isEmpty)
        XCTAssertEqual(index.search("义眼").matches, [
            HelpSearchMatch(blockID: 1, part: .item(1), range: NSRange(location: 2, length: 2))
        ])
        XCTAssertEqual(index.search("绿").matches.map(\.part), [.item(0)])
        let result = index.search("missing")
        let match = try XCTUnwrap(result.matches.first)
        XCTAssertEqual(match.part.scrollPart, .cell(1, 1))
        XCTAssertEqual(result.highlights(blockID: 2, part: .cell(1, 1), current: match).current,
                       NSRange(location: 0, length: 7))
    }

    @MainActor
    private func iconLegends(_ language: AppLanguage) throws -> [HelpIconLegend] {
        let markdown = try loadGuide(language, includeSpecial: false)
        return HelpMarkdownParser.parse(markdown).compactMap { block in
            guard case let .iconLegend(legend) = block.content else { return nil }
            return legend
        }
    }

    @MainActor
    func testLocalizedIconLegendsKeepAllActionsAndStatusColors() throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let expected = [
            ["puzzlepiece.extension", "externaldrive", "questionmark.circle", "gearshape"],
            ["cup.and.saucer.fill", "lock.shield", "power", "heart.fill", "cyber-eye", "info.circle", "sun.max.fill", "moon.fill"],
            ["circle.fill", "circle.fill", "circle.fill", "circle.fill"],
            ["arrow.clockwise", "externaldrive", "pencil", "eye", "eject", "externaldrive.badge.xmark",
             "wrench.and.screwdriver", "character.cursor.ibeam", "internaldrive"]
        ]
        for language in AppLanguage.allCases {
            let groups = try iconLegends(language)
            XCTAssertEqual(groups.map(\.style), [.grid, .grid, .status, .grid], language.rawValue)
            for (group, icons) in zip(groups, expected) {
                XCTAssertEqual(group.entries.compactMap { $0.symbol.name ?? $0.symbol.asset }, icons, language.rawValue)
                XCTAssertFalse(group.entries.contains { $0.label.contains("·") || $0.label.contains("{") }, language.rawValue)
                if group.style == .status {
                    XCTAssertEqual(group.entries.compactMap(\.symbol.tintName), ["green", "orange", "gray", "red"], language.rawValue)
                    XCTAssertEqual(group.entries.compactMap(\.detail).count, 4, language.rawValue)
                }
            }
        }
    }

    @MainActor
    func testIconLegendLayoutReflowsAndAlignsDescriptions() throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 636, height: 800),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        func texts(in view: NSView) -> [NSTextView] {
            if let text = view as? NSTextView { return [text] }
            return view.subviews.flatMap { texts(in: $0) }
        }
        for language in [AppLanguage.zhCN, .ru] {
            for group in try iconLegends(language) {
                let host = NSHostingView(rootView: HelpIconLegendView(
                    legend: group, blockID: 0, font: .systemFont(ofSize: 14), highlights: { _ in HelpTextHighlights() }
                ).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading))
                host.sizingOptions = []
                window.contentView = host
                for width: CGFloat in [636, 300, 180, 636] {
                    window.setContentSize(NSSize(width: width, height: 800))
                    host.layoutSubtreeIfNeeded()
                    let cells = texts(in: host)
                    let status = group.style == .status
                    XCTAssertEqual(cells.count, group.entries.count * (status ? 2 : 1))
                    for cell in cells {
                        let rect = cell.convert(cell.bounds, to: host)
                        XCTAssertGreaterThanOrEqual(rect.minX, 0, cell.string)
                        XCTAssertLessThanOrEqual(rect.maxX, width + 1, cell.string)
                        let layout = try XCTUnwrap(cell.layoutManager)
                        let container = try XCTUnwrap(cell.textContainer)
                        layout.ensureLayout(for: container)
                        let used = layout.usedRect(for: container)
                        XCTAssertLessThanOrEqual(used.maxX, rect.width + 1, cell.string)
                        XCTAssertLessThanOrEqual(used.maxY, rect.height + 1, cell.string)
                    }
                    let columns = Set(cells.map { $0.convert($0.bounds, to: host).minX.rounded() }).count
                    if status {
                        XCTAssertEqual(columns, 2)
                    } else if width == 180 {
                        XCTAssertEqual(columns, 1)
                    } else if language == .zhCN {
                        let wide = group.entries.count == 9 ? 3 : 4
                        XCTAssertEqual(columns, width == 636 ? wide : 2)
                    }
                }
            }
        }
    }
}
