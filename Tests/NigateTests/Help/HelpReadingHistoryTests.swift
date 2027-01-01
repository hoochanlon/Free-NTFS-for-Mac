import SwiftUI
import XCTest
@testable import Nigate

final class HelpReadingHistoryTests: XCTestCase {
    private let guide = """
    ## 入门
    ### 关于
    ## 特别篇
    ### 故事
    开头。

    读到这里。

    ![插图](example.jpg)

    读到这里。
    """

    private func bookmark(block: Int = 5, anchorY: CGFloat = 0.25) throws -> HelpReadingBookmark {
        let blocks = HelpMarkdownParser.parse(guide)
        let index = HelpReadingIndex(blocks: blocks)
        var navigation = HelpOutlineNavigation(outline: HelpMarkdownIndex.outline(in: blocks))
        navigation.follow(3)
        navigation.toggle(0)
        return try XCTUnwrap(index.bookmark(at: .init(blockID: block, anchorY: anchorY), navigation: navigation))
    }

    private func restore(_ bookmark: HelpReadingBookmark, in text: String, reference: String? = nil) -> HelpOutlineNavigation {
        let blocks = HelpMarkdownParser.parse(text)
        return HelpReadingIndex(blocks: blocks).restore(bookmark, reference: reference,
                                                        outline: HelpMarkdownIndex.outline(in: blocks))
    }

    func testInsertedContentPreservesRepeatedParagraphAndOutline() throws {
        let saved = try bookmark(block: 7)
        XCTAssertEqual(saved.block.occurrence, 1)
        let edited = guide.replacingOccurrences(of: "开头。", with: "新增段落。\n\n开头。")
        let navigation = restore(saved, in: "## 新章节\n" + edited)
        XCTAssertEqual(navigation.pendingJump?.position, .init(blockID: 9, anchorY: 0.25))
        XCTAssertEqual(navigation.activeHeadingID, 4)
        XCTAssertEqual(navigation.manual, [1])
        XCTAssertEqual(navigation.automatic, [3])
    }

    func testRestoresCollapsedBranchAndImageProgressWithoutSavingMediaState() throws {
        let blocks = HelpMarkdownParser.parse(guide)
        let index = HelpReadingIndex(blocks: blocks)
        var navigation = HelpOutlineNavigation(outline: HelpMarkdownIndex.outline(in: blocks))
        navigation.follow(3)
        navigation.toggle(2)
        let position = HelpReadingPosition(blockID: 6, anchorY: 0.65)
        let saved = try XCTUnwrap(index.bookmark(at: position, navigation: navigation))
        let restored = restore(saved, in: guide)
        XCTAssertEqual(restored.pendingJump?.position, position)
        XCTAssertFalse(restored.isExpanded(2))
        XCTAssertEqual(restored.activeHeadingID, 3)
        let data = try JSONEncoder().encode(saved)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("example.jpg"))
    }

    func testRemovedParagraphFallsBackToSectionThenChapter() throws {
        let saved = try bookmark()
        let edited = guide.replacingOccurrences(of: "读到这里。", with: "替换后的文字。")
        let section = restore(saved, in: edited)
        XCTAssertEqual(section.pendingJump?.position, .init(blockID: 3))
        XCTAssertEqual(section.activeHeadingID, 3)
        let chapter = restore(saved, in: edited.replacingOccurrences(of: "### 故事", with: "### 新小节"))
        XCTAssertEqual(chapter.pendingJump?.position, .init(blockID: 2))
        XCTAssertNil(restore(saved, in: "## 入门\n### 故事\n读到这里。").pendingJump)
    }

    func testExplicitJumpWinsOverHistoryAndInitialLayout() throws {
        let saved = try bookmark()
        var navigation = restore(saved, in: guide, reference: "#关于")
        XCTAssertEqual(navigation.pendingJump?.position, .init(blockID: 1))
        navigation.follow(0)
        let index = HelpReadingIndex(blocks: HelpMarkdownParser.parse(guide))
        let pending = try XCTUnwrap(index.bookmark(at: .init(blockID: 0), navigation: navigation))
        XCTAssertEqual(pending.block.section, "#关于")
        XCTAssertEqual(pending.selection, "#关于")
        XCTAssertEqual(restore(saved, in: guide, reference: "#无效").pendingJump?.position,
                       .init(blockID: 5, anchorY: 0.25))
    }

    @MainActor
    func testDefaultEnabledAndIndependentLanguagesSurviveRelaunch() throws {
        let suite = "NigateTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = HelpReadingHistory(defaults: defaults)
        XCTAssertTrue(history.isEnabled)
        let chinese = try bookmark(), english = try bookmark(block: 6)
        history.update(chinese, for: .zhCN)
        history.languageChanged()
        XCTAssertNil(history.bookmark(for: .en))
        history.update(english, for: .en)
        history.flush()
        let reopened = HelpReadingHistory(defaults: defaults)
        XCTAssertEqual(reopened.bookmark(for: .zhCN), chinese)
        XCTAssertEqual(reopened.bookmark(for: .en), english)
        XCTAssertNil(reopened.bookmark(for: .ja))
    }

    @MainActor
    func testDisablingClearsAllSavedPositionsButKeepsSessionUntilLanguageChange() throws {
        let suite = "NigateTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = HelpReadingHistory(defaults: defaults)
        let first = try bookmark(), next = try bookmark(block: 6)
        history.update(first, for: .en)
        history.update(first, for: .zhCN)
        history.flush()
        history.update(next, for: .zhCN)
        history.setEnabled(false, for: .zhCN)
        XCTAssertEqual(history.bookmark(for: .zhCN), next)
        XCTAssertNil(history.bookmark(for: .en))
        history.update(first, for: .zhCN)
        history.flush()
        XCTAssertEqual(history.bookmark(for: .zhCN), first)
        XCTAssertNil(defaults.data(forKey: "help.readingPositions"))
        let reopened = HelpReadingHistory(defaults: defaults)
        XCTAssertFalse(reopened.isEnabled)
        XCTAssertNil(reopened.bookmark(for: .zhCN))
        history.languageChanged()
        XCTAssertNil(history.bookmark(for: .zhCN))
    }

    @MainActor
    func testReEnablingSavesCurrentSessionImmediately() throws {
        let suite = "NigateTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = HelpReadingHistory(defaults: defaults)
        history.setEnabled(false, for: .zhCN)
        let latest = try bookmark(block: 7)
        history.update(latest, for: .zhCN)
        history.setEnabled(true, for: .zhCN)
        let reopened = HelpReadingHistory(defaults: defaults)
        XCTAssertTrue(reopened.isEnabled)
        XCTAssertEqual(reopened.bookmark(for: .zhCN), latest)
    }

    @MainActor
    func testToolbarToggleAndReopeningGuideInSameSession() async throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let suite = "NigateTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(settings: AppSettings(language: .zhCN), hasGuide: true, readingDefaults: defaults) { _ in }
        let rect = NSRect(x: 0, y: 0, width: 900, height: 540)
        let window = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        defer { window.close() }

        func showsTarget(in view: NSView) -> Bool {
            if let text = view as? NSTextView, !text.visibleRect.isEmpty, text.string.contains("任选一种方式检查") {
                return true
            }
            return view.subviews.contains { showsTarget(in: $0) }
        }
        func openGuide(reference: String? = nil) async throws {
            model.setTab(.help, helpAnchor: reference)
            let host = NSHostingView(rootView: HelpPane().environmentObject(model))
            host.sizingOptions = []
            window.contentView = host
            window.orderFront(nil)
            for _ in 0..<50 {
                host.layoutSubtreeIfNeeded()
                if showsTarget(in: host) { break }
                try await Task.sleep(for: .milliseconds(20))
            }
            XCTAssertTrue(showsTarget(in: host))
            XCTAssertEqual(model.guideReading.bookmark(for: .zhCN)?.block.section, "#检查更新")
        }

        try await openGuide(reference: "#检查更新")
        XCTAssertTrue(model.guideReading.isEnabled)
        // 搜索左侧的书签，点击不应滚动正文。
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: NSPoint(x: rect.width - 75, y: rect.height - 24), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1
            )))
        }
        await Task.yield()
        XCTAssertFalse(model.guideReading.isEnabled)
        XCTAssertTrue(showsTarget(in: try XCTUnwrap(window.contentView)))
        model.setTab(.devices)
        window.contentView = nil
        await Task.yield()
        try await openGuide()
        XCTAssertNil(HelpReadingHistory(defaults: defaults).bookmark(for: .zhCN))
    }
}
