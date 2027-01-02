import AppKit
import SwiftUI
import XCTest
@testable import Nigate

extension HelpMarkdownParserTests {
    @MainActor
    func testCyberpunkReadingAdvisoryPrecedesFirstSectionAndWrapsBadges() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let names = ["16-plus", "violence", "blood", "sexual-themes", "bad-language", "distress", "substances", "flashing-lights"]
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
            let chapter = try XCTUnwrap(HelpMarkdownIndex.outline(in: blocks).last)
            let firstSection = try XCTUnwrap(chapter.children.first?.heading)
            let intro = Array(blocks[(chapter.heading.blockID + 1)..<firstSection.blockID])
            guard intro.count == 1, case let .advisory(advisory) = intro[0].content else {
                return XCTFail("特别篇开场应为一张完整的阅读警告面板：\(language.rawValue)")
            }
            if language == .system || language == .zhCN {
                XCTAssertEqual(firstSection.title, "序章：欢迎来到逐梦之城")
                XCTAssertEqual(advisory.title, "阅读提示")
                XCTAssertEqual(advisory.summary, "本篇含有暴力与流血场景、死亡描写、性暗示及粗俗语言，部分内容涉及精神崩溃、自杀暗示与成瘾性物质滥用，可能引起不适。")
                XCTAssertEqual(advisory.warningTitle, "光敏性警告")
                XCTAssertEqual(advisory.warning, "部分画面含有快速闪烁效果，请对光刺激敏感的读者谨慎观看。")
                XCTAssertEqual(advisory.recommendation, "建议年满 16 岁阅读。")
            }
            let slides = advisory.badges
            XCTAssertEqual(slides.first?.alt, "16+")
            XCTAssertTrue(slides.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            XCTAssertEqual(slides.map(\.name), names.map { "cyberpunk2027/ratings/rating-\($0).svg" })
            XCTAssertEqual(HelpIntroImages.names(in: blocks), slides.map(\.name), language.rawValue)
            let images = HelpImageLayout.previewImages(slides)
            XCTAssertEqual(images.count, 8)
            let index = HelpSearchIndex(blocks: intro)
            // 用各语言的正文关键词查找，确保搜索不会重复命中图标的辅助说明。
            let terms: (summary: String, flashes: String, age: String) = switch language {
            case .system, .zhCN: ("自杀暗示", "快速闪烁", "年满 16 岁")
            case .zhTW: ("自殺暗示", "快速閃爍", "年滿 16 歲")
            case .ja: ("自殺", "激しい点滅", "16歳以上")
            case .ko: ("자살", "빠르게 깜빡", "만 16세 이상")
            case .en: ("suicide", "flashing lights", "16 and up")
            case .de: ("Suizid", "Lichtblitze", "ab 16 Jahren")
            case .ru: ("самоубийство", "частые вспышки света", "от 16 лет")
            case .uk: ("самогубство", "часті спалахи світла", "від 16 років")
            case .esMX: ("suicidio", "destellos rápidos", "16 años")
            case .ptBR: ("suicídio", "luzes piscando rapidamente", "16 anos")
            case .fr: ("suicide", "flashs lumineux rapides", "16 ans")
            }
            let queries = [advisory.title, terms.summary, advisory.warningTitle, terms.flashes, terms.age]
            for (position, query) in queries.enumerated() {
                let matches = index.search(query).matches
                XCTAssertEqual(matches.map(\.blockID), [intro[0].id], "\(language.rawValue): \(query)")
                XCTAssertEqual(matches.map(\.part), [.item(position)], "\(language.rawValue): \(query)")
            }

            let host = NSHostingController(rootView: HelpRatingRow(slides: slides).padding(.horizontal, 18))
            let wide = host.sizeThatFits(in: CGSize(width: 740, height: 600))
            let narrow = host.sizeThatFits(in: CGSize(width: 320, height: 600))
            XCTAssertEqual(wide.height, 68, accuracy: 1)
            XCTAssertEqual(narrow.height, 2 * wide.height + 8, accuracy: 1)
            XCTAssertLessThanOrEqual(narrow.width, 320)

            let selection = HelpTextSelection()
            let blockID = intro[0].id
            let results = index.search(terms.flashes)
            let card = HelpAdvisoryCard(advisory: advisory, blockID: blockID, font: .systemFont(ofSize: 14)) { part in
                results.highlights(blockID: blockID, part: part, current: results.matches.first)
            }
            let panel = NSHostingController(rootView: card.environment(\.helpSelectionBlock, .init(selection: selection, id: blockID)))
            let full = panel.sizeThatFits(in: CGSize(width: 740, height: 900))
            let compact = panel.sizeThatFits(in: CGSize(width: 320, height: 900))
            XCTAssertLessThanOrEqual(compact.width, 320)
            XCTAssertGreaterThan(compact.height, full.height + 68)
            panel.view.frame.size = compact
            panel.view.layoutSubtreeIfNeeded()
            let texts = selection.views.allObjects
            XCTAssertEqual(Set(texts.map(\.string)), [advisory.title, advisory.summary, advisory.warningTitle,
                                                     advisory.warning, advisory.recommendation])
            let warning = try XCTUnwrap(texts.first { $0.string == advisory.warning })
            let range = try XCTUnwrap(results.matches.first?.range)
            XCTAssertNotNil(warning.layoutManager?.temporaryAttribute(.backgroundColor, atCharacterIndex: range.location, effectiveRange: nil))
        }
    }

    @MainActor
    func testSpecialIntroPreparesOnlyItsOpeningImagesAndReusesThem() async throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let blocks = HelpMarkdownParser.parse(try loadGuide(.zhCN, includeSpecial: true))
        let names = HelpIntroImages.names(in: blocks)
        let cache = HelpIntroImages()
        XCTAssertTrue(HelpIntroImages.names(in: Array(blocks.prefix(10))).isEmpty)
        await cache.prepare(names)
        XCTAssertEqual(Set(cache.images.keys), Set(names))
        let prepared = cache.images
        await cache.prepare(names)
        let slides = names.map { HelpSlide(name: $0, alt: "") }
        let badges = HelpImageLayout.previewImages(slides, prepared: cache.images)
        XCTAssertEqual(badges.count, 8)
        for badge in badges {
            XCTAssertTrue(badge.image === prepared[slides[badge.id].name])
        }
    }

    @MainActor
    func testIntroCanStillPrepareAnImmediatelyFollowingScreenshot() async throws {
        let screenshot = "images/1.jpg"
        let badge = HelpSlide(name: "images/2.jpg", alt: "Badge")
        let advisory = HelpReadingAdvisory(title: "Title", badges: [badge], summary: "Summary",
                                           warningTitle: "Warning", warning: "Text", recommendation: "Age")
        let following = HelpMarkdownParser.parse("### Title\n\nText\n\n![](\(screenshot))")
        XCTAssertTrue(HelpIntroImages.names(in: following).isEmpty)
        let intro = [HelpBlock(id: -1, content: .advisory(advisory))] + following
        let names = HelpIntroImages.names(in: intro)
        XCTAssertEqual(names, [badge.name, screenshot])
        let cache = HelpIntroImages()
        await cache.prepare(names)
        let thumbnail = try XCTUnwrap(cache.images[screenshot])
        let url = try XCTUnwrap(HelpImageLayout.url(for: screenshot))
        let original = try XCTUnwrap(NSImage(contentsOf: url))
        XCTAssertEqual(thumbnail.size.width / thumbnail.size.height, original.size.width / original.size.height, accuracy: 0.002)
        XCTAssertLessThanOrEqual(thumbnail.size.width, HelpImageLayout.width * 2)
        await cache.prepare(names)
        XCTAssertTrue(cache.images[screenshot] === thumbnail)
    }

    @MainActor
    func testCyberpunkWordmarkRejectsUnrelatedHeadings() {
        _ = NSApplication.shared
        XCTAssertNil(HelpCyberpunkHeading(source: "特别篇：赛博朋克 2028", highlights: .init()))
        XCTAssertNil(HelpCyberpunkHeading(source: "特別篇：電馭叛客 2028", highlights: .init()))
        XCTAssertNil(HelpCyberpunkHeading(source: "特別編：サイバーパンク 2028", highlights: .init()))
        XCTAssertNil(HelpCyberpunkHeading(source: "Special Feature: Cyberpunk 2028", highlights: .init()))
        XCTAssertNil(HelpCyberpunkHeading(source: "Other: Cyberpunk 2027", highlights: .init()))
    }

    @MainActor
    func testCyberpunkWordmarkAndSourceOptionsFitCardBeforeDownload() throws {
        try requireHelpSpecialPack()
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        let previousSource = L10n.guideSource.value
        defer {
            L10n.apply(previousLanguage)
            L10n.guideSource.set(previousSource)
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let pack = HelpContentPack(store: GuidePackStore(root: root))
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            let title = L10n.t("dlc.title")
            let image = try XCTUnwrap(HelpCyberpunkHeading.cardArtwork(for: title), language.rawValue)
            XCTAssertEqual(image.size.width / image.size.height, 660.0 / 148, accuracy: 0.01)
            XCTAssertNil(HelpCyberpunkHeading(source: title, highlights: .init()), language.rawValue)
            for width in [320, 620] {
                pack.source = width == 320 ? .ghProxy : .github
                let renderer = ImageRenderer(content: HelpContentPackCard(pack: pack))
                renderer.proposedSize = ProposedViewSize(width: CGFloat(width), height: nil)
                XCTAssertEqual(try XCTUnwrap(renderer.cgImage).width, width, language.rawValue)
            }
        }
    }

    @MainActor
    func testCyberpunkSourcesStayOnOneLineAtCardWidth() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        let previousSource = L10n.guideSource.value
        defer {
            L10n.apply(previousLanguage)
            L10n.guideSource.set(previousSource)
        }
        L10n.apply(.zhCN)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let pack = HelpContentPack(store: GuidePackStore(root: root))
        for source in [UpdateDownloadSource.github, .ghProxy] {
            pack.source = source
            let renderer = ImageRenderer(content: HelpContentPackSources(pack: pack))
            renderer.proposedSize = ProposedViewSize(width: 440, height: nil)
            let image = try XCTUnwrap(renderer.cgImage)
            XCTAssertEqual(image.width, 440)
            XCTAssertLessThanOrEqual(image.height, 32, "下载源和两个选项应排在一行")
        }
    }

    @MainActor
    func testCyberpunkPackStatusFitsLocalizedCardWidths() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let phases: [HelpContentPack.Phase] = [
            .preparing, .downloading(0, 210_000_000, 0), .downloading(127_000_000, 210_000_000, 3_456_789),
            .verifying, .installing, .failed("dlc.storageError"), .ready
        ]
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            for phase in phases {
                // 对应 320 pt 窄卡扣除内边距后的宽度，以及宽卡的操作区上限。
                for width in [272, 440] {
                    let status = HelpContentPackStatus(phase: phase, source: width == 272 ? .ghProxy : .github)
                        .multilineTextAlignment(.center).foregroundStyle(.white)
                    let renderer = ImageRenderer(content: status)
                    renderer.proposedSize = ProposedViewSize(width: CGFloat(width), height: nil)
                    let context = "\(language.rawValue) \(phase) @ \(width)"
                    let image = try XCTUnwrap(renderer.cgImage, context)
                    XCTAssertLessThanOrEqual(image.width, width, context)
                    XCTAssertGreaterThan(image.height, 0, context)
                }
            }
        }
    }

    @MainActor
    func testCyberpunkWordmarkKeepsHeadingTextAndFitsGuideWidths() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        var images: [AppLanguage: NSImage] = [:]
        for language in AppLanguage.allCases {
            let guide = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
            let title = try XCTUnwrap(HelpMarkdownIndex.outline(in: guide).last?.heading.title)
            for width: CGFloat in [740, 320] {
                images[language] = try checkCyberpunkWordmark(title: title, width: width)
            }
        }
        let simplified = try XCTUnwrap(images[.zhCN])
        let traditional = try XCTUnwrap(images[.zhTW])
        let japanese = try XCTUnwrap(images[.ja])
        let english = try XCTUnwrap(images[.en])
        let distinct = Set([simplified, traditional, japanese, english].map(ObjectIdentifier.init))
        XCTAssertEqual(distinct.count, 4)
        for (language, image) in images {
            let expected = switch language {
            case .system, .zhCN: simplified
            case .zhTW: traditional
            case .ja: japanese
            default: english
            }
            XCTAssertTrue(image === expected, language.rawValue)
        }
    }

    @MainActor
    private func checkCyberpunkWordmark(title: String, width: CGFloat) throws -> NSImage {
        let blocks = HelpMarkdownParser.parse("## \(title)")
        let anchors = HelpHeadingAnchors(blocks: blocks)
        if title == "特别篇：赛博朋克 2027" {
            XCTAssertEqual(anchors.resolve("#特别篇赛博朋克-2027")?.blockID, 0)
        } else if title == "特別篇：電馭叛客 2027" {
            XCTAssertEqual(anchors.resolve("#特別篇電馭叛客-2027")?.blockID, 0)
        } else if title == "特別編：サイバーパンク 2027" {
            XCTAssertEqual(anchors.resolve("#特別編サイバーパンク-2027")?.blockID, 0)
            XCTAssertEqual(HelpSearchIndex(blocks: blocks).search("サイバーパンク").matches.first?.blockID, 0)
        } else if title == "Special Feature: Cyberpunk 2027" {
            XCTAssertEqual(anchors.resolve("#special-feature-cyberpunk-2027")?.blockID, 0)
        }
        let results = HelpSearchIndex(blocks: blocks).search("2027")
        let match = try XCTUnwrap(results.matches.first)
        let highlights = results.highlights(blockID: 0, part: .body, current: match)
        let selection = HelpTextSelection()
        let heading = try XCTUnwrap(HelpCyberpunkHeading(source: title, highlights: .init()), title)
        let block = HelpSelectionBlock(selection: selection, id: 0)
        let host = NSHostingController(rootView: heading.environment(\.helpSelectionBlock, block))
        let size = host.sizeThatFits(in: CGSize(width: width, height: 240))
        XCTAssertEqual(size.height, min(width, 480) / 5, accuracy: 1)
        host.view.frame.size = size
        host.view.layoutSubtreeIfNeeded()
        let text = try XCTUnwrap(selection.views.allObjects.first)
        XCTAssertEqual(text.string, title)
        let image = try XCTUnwrap(text.cyberpunkWordmark)
        XCTAssertEqual(image.size.width / image.size.height, 660.0 / 148, accuracy: 0.01)
        let layout = try XCTUnwrap(text.layoutManager)
        let container = try XCTUnwrap(text.textContainer)
        layout.ensureLayout(for: container)
        var lines = 0
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, _, _ in lines += 1 }
        XCTAssertEqual(lines, 1, title)
        text.setSelectedRange(match.range)
        XCTAssertEqual((text.string as NSString).substring(with: text.selectedRange()), "2027")
        text.setSelectedRange(NSRange(location: 0, length: 0))
        let searching = try XCTUnwrap(HelpCyberpunkHeading(source: title, highlights: highlights))
        host.rootView = searching.environment(\.helpSelectionBlock, block)
        host.view.layoutSubtreeIfNeeded()
        XCTAssertNil(text.cyberpunkWordmark)
        XCTAssertNotNil(layout.temporaryAttribute(.backgroundColor, atCharacterIndex: match.range.location, effectiveRange: nil))
        XCTAssertEqual(host.sizeThatFits(in: CGSize(width: width, height: 240)), size)
        return image
    }
}
