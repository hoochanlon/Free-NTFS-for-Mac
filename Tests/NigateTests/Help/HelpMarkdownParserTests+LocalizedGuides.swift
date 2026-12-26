import AppKit
import SwiftUI
import XCTest
@testable import Nigate

extension HelpMarkdownParserTests {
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

    private static func cyberpunkImage(_ number: Int) -> String {
        let ext = number == 8 ? "gif" : "jpg"
        return "images/cyberpunk2027/figures/2027-\(String(format: "%02d", number)).\(ext)"
    }

    private static let outsideImages = (7...9).map { cyberpunkImage($0) }
    private static let storyImageRow = (10...12).map { cyberpunkImage($0) }
    private static let davidLifeGrid = (17...25).map { cyberpunkImage($0) }
    private static let davidTributeImage = "images/cyberpunk2027/Lucy and David/David Martinez/2076-1.jpg"
    private static let davidSandevistanImage = "images/cyberpunk2027/Lucy and David/David Martinez/2076-2.jpg"
    private static let moonBraindanceImage = "images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-1.jpg"
    private static let moonlitKissImage = "images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-2.jpg"
    private static let lucyOnMoonImage = "images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-3.jpg"
    private static let endingOneSlides = (26...28).map { cyberpunkImage($0) }

    func testImageGridRowsKeepReadingOrderAndAtMostThreeImagesPerRow() {
        XCTAssertEqual(HelpImageLayout.gridRows(for: 3), [0..<2, 2..<3])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 5), [0..<3, 3..<5])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 6), [0..<3, 3..<6])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 7), [0..<3, 3..<5, 5..<7])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 9), [0..<3, 3..<6, 6..<9])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 10), [0..<3, 3..<6, 6..<8, 8..<10])
    }

    func testLocalizedGuidesUseOneImageGridAtTheEndOfDavidsLife() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in AppLanguage.allCases {
            let markdown = try loadGuide(language)
            XCTAssertEqual(markdown.components(separatedBy: Self.cyberpunkImage(13)).count - 1, 1, language.rawValue)

            let blocks = HelpMarkdownParser.parse(markdown)
            let grids = blocks.compactMap { block -> [HelpSlide]? in
                guard case let .imageGrid(slides) = block.content else { return nil }
                return slides
            }
            XCTAssertEqual(grids.count, 1, language.rawValue)
            guard let slides = grids.first else { continue }
            XCTAssertEqual(slides.map(\.name), Self.davidLifeGrid, language.rawValue)
            for slide in slides {
                XCTAssertTrue(slide.alt.isEmpty, "\(language.rawValue): \(slide.name)")
                XCTAssertNotNil(L10n.resource("Help/\(slide.name)"), "\(language.rawValue): \(slide.name)")
            }
        }
    }

    func testLocalizedDavidGridCreditsKeepAttributionsCommentLinksAndSearchRanges() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let poet = "@不世出的作词家"
        let imageSource = "@小克莱哟"
        let title = "赛博朋克：大卫，你太依赖“使俺胃舒坦”了"
        let video = "https://www.bilibili.com/video/BV1A3yNzjEVt"
        let davidImageVideo = "https://www.bilibili.com/video/BV1AEk6zrEiP"
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let grid = try XCTUnwrap(blocks.first {
                if case .imageGrid = $0.content { return true }
                return false
            }, language.rawValue)
            let caption = try XCTUnwrap(grid.imageCaption, language.rawValue)
            XCTAssertFalse(caption.isEmpty || caption.contains("\n") || caption.contains("[") || caption.contains("@"), language.rawValue)
            XCTAssertEqual(grid.footnoteGroups.count, 4, language.rawValue)
            let index = HelpSearchIndex(blocks: [grid])
            XCTAssertEqual(index.search(caption).matches.map(\.part), [.footnoteTitle], language.rawValue)
            XCTAssertTrue(index.search("david-grid").matches.isEmpty, language.rawValue)
            XCTAssertTrue(index.search("@不寻轨迹的风").matches.isEmpty, language.rawValue)

            if language == .system || language == .zhCN {
                XCTAssertEqual(index.search("动画截图均出自《赛博朋克：边缘行者》").matches.map(\.part), [.footnote(0)])
                XCTAssertEqual(index.search("图中诗作").matches.map(\.part), [.footnote(1)])
                XCTAssertEqual(index.search("部分配图").matches.map(\.part), [.footnote(2), .footnote(3)])
                XCTAssertEqual(index.search("评论区的网友分享").matches.map(\.part), [.footnote(3)])
            }

            // nil 表示不含链接的动画来源或评论区说明。
            let expected: [[(String, String)?]] = [
                [nil],
                [(poet, "https://space.bilibili.com/398389415")],
                [(imageSource, "https://space.bilibili.com/360245186")],
                [nil, (title, video), ("夜之城没有活着的传奇单王", davidImageVideo)]
            ]
            for (group, links) in expected.enumerated() {
                let source = try XCTUnwrap(grid.footnoteGroups.dropFirst(group).first, language.rawValue)
                let text = NSMutableAttributedString(attributedString: HelpInlineText.parse(source))
                HelpInlineText.embedSymbols(in: text, font: .preferredFont(forTextStyle: .body), color: .labelColor)
                let part = HelpTextPart.footnote(group)
                let lines = source.components(separatedBy: "\n")
                XCTAssertEqual(lines.count, links.count, language.rawValue)
                for (line, link) in zip(lines, links) {
                    guard let (label, destination) = link else {
                        XCTAssertFalse(line.isEmpty || line.contains("@") || line.contains("]("), language.rawValue)
                        continue
                    }
                    XCTAssertTrue(line.contains(label), "\(language.rawValue): \(label)")
                    let range = (text.string as NSString).range(of: label)
                    guard range.location != NSNotFound else { continue }
                    let url = text.attribute(.link, at: range.location, effectiveRange: nil) as? URL
                    XCTAssertEqual(url?.absoluteString, destination, language.rawValue)
                    XCTAssertTrue(index.search(destination).matches.isEmpty, language.rawValue)
                    let result = index.search(label)
                    let match = HelpSearchMatch(blockID: grid.id, part: part, range: range)
                    XCTAssertEqual(result.matches, [match], language.rawValue)
                    XCTAssertEqual(result.highlights(blockID: grid.id, part: part, current: match).current, range, language.rawValue)
                    XCTAssertEqual(part.scrollPart, .footnoteTitle)
                    if label != poet {
                        let string = text.string as NSString
                        let lineRange = string.lineRange(for: range)
                        let icon = string.range(of: "\u{FFFC}", options: [], range: lineRange)
                        guard icon.location != NSNotFound else {
                            XCTFail("Missing link icon for \(label): \(language.rawValue)")
                            continue
                        }
                        let iconURL = text.attribute(.link, at: icon.location, effectiveRange: nil) as? URL
                        XCTAssertEqual(iconURL?.absoluteString, destination, language.rawValue)
                    }
                }
            }
        }
    }

    @MainActor
    func testFigureFootnoteFitsCreditsWithoutReservingScrollHeight() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let blocks = HelpMarkdownParser.parse(try loadGuide(.zhCN))
        let groups = try XCTUnwrap(blocks.first { !$0.footnoteGroups.isEmpty }).footnoteGroups

        func size(_ groups: [String]) -> CGSize {
            let host = NSHostingController(rootView: HelpFootnoteContent(
                groups: groups, highlights: groups.map { _ in HelpTextHighlights() }, activeGroup: nil
            ))
            return host.sizeThatFits(in: CGSize(width: 800, height: 600))
        }

        let short = size(["图文来源"])
        let credits = size(groups)
        let long = size([String(repeating: "图文来源与致谢", count: 100)])
        XCTAssertGreaterThan(short.height, 20)
        XCTAssertLessThan(short.height, 60)
        XCTAssertLessThan(short.width, credits.width)
        XCTAssertGreaterThan(credits.height, short.height)
        XCTAssertLessThan(credits.height, 210, "四组来源与致谢不应撑满滚动区")
        XCTAssertGreaterThan(long.height, credits.height)
        XCTAssertLessThanOrEqual(long.height, 260)
        XCTAssertLessThanOrEqual(long.width, 368)
    }

    @MainActor
    func testFigureFootnoteCentersLinesStartingWithLinkedIcons() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let blocks = HelpMarkdownParser.parse(try loadGuide(.zhCN))
        let groups = try XCTUnwrap(blocks.first {
            if case .imageGrid = $0.content { return true }
            return false
        }).footnoteGroups
        let host = NSHostingController(rootView: HelpFootnoteContent(
            groups: groups, highlights: groups.map { _ in HelpTextHighlights() }, activeGroup: nil
        ))
        let size = host.sizeThatFits(in: CGSize(width: 800, height: 600))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = host.view
        host.view.layoutSubtreeIfNeeded()

        func texts(in view: NSView) -> [NSTextView] {
            if let text = view as? NSTextView { return [text] }
            return view.subviews.flatMap { texts(in: $0) }
        }
        let views = texts(in: host.view)
        XCTAssertEqual(views.count, groups.count)
        for text in views {
            let container = try XCTUnwrap(text.textContainer)
            let layout = try XCTUnwrap(text.layoutManager)
            layout.ensureLayout(for: container)
            let origin = text.convert(text.textContainerOrigin, to: host.view).x
            let center = host.view.bounds.midX
            let glyphs = layout.glyphRange(for: container)
            XCTAssertGreaterThan(glyphs.length, 0)
            layout.enumerateLineFragments(forGlyphRange: glyphs) { _, used, _, _, _ in
                XCTAssertEqual(origin + used.midX, center, accuracy: 1, text.string)
            }
        }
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

    @MainActor
    func testLocalizedGuidesKeepHeadingCollapseAndGlitchSeparate() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let marked = blocks.filter { $0.headingEffect != nil }
            XCTAssertEqual(marked.count, 1, language.rawValue)
            let block = try XCTUnwrap(marked.first, language.rawValue)
            guard case let .heading(3, title) = block.content else { return XCTFail(language.rawValue) }
            let broadcast = try XCTUnwrap(blocks.dropFirst(block.id + 1).first, language.rawValue)
            XCTAssertEqual(broadcast.paragraphEffect, .glitchKeywords, language.rawValue)
            let text = HelpInlineText.searchableString(title) as String
            let effect = try XCTUnwrap(block.headingEffect)
            let collapse = try XCTUnwrap(effect.collapse, language.rawValue)
            XCTAssertEqual(NSIntersectionRange(effect.glitch, collapse).length, 0)
            XCTAssertLessThan(effect.glitch.length + collapse.length, text.utf16.count)
            if language == .system || language == .zhCN {
                XCTAssertEqual(text, "功绩社会的赛博精神病")
                XCTAssertEqual(collapse, (text as NSString).range(of: "功绩社会"))
                XCTAssertEqual(effect.glitch, (text as NSString).range(of: "赛博精神病"))
            }
            let expectedHeartbeat: String = switch language {
            case .system, .zhCN, .zhTW: "的"
            case .ja: "の"
            case .ko: "의"
            case .en, .de: "in"
            case .ru: "в"
            case .uk: "у"
            case .esMX: "en"
            case .ptBR: "na"
            case .fr: "dans"
            }
            let heartbeat = try XCTUnwrap(effect.heartbeat, language.rawValue)
            XCTAssertEqual((text as NSString).substring(with: heartbeat), expectedHeartbeat, language.rawValue)
            let ordered = [effect.glitch, collapse].sorted { $0.location < $1.location }
            XCTAssertLessThanOrEqual(NSMaxRange(ordered[0]), heartbeat.location, language.rawValue)
            XCTAssertLessThanOrEqual(NSMaxRange(heartbeat), ordered[1].location, language.rawValue)

            guard case let .paragraph(keywords) = broadcast.content else { return XCTFail(language.rawValue) }
            let word = (text as NSString).substring(with: effect.glitch)
            let keywordColors = HelpGlitchKeywords.colors(in: keywords, shift: 0)
            let keyword = try XCTUnwrap(keywordColors.first { range, _ in
                let phrase = (keywords as NSString).substring(with: range).trimmingCharacters(in: .whitespaces)
                return phrase.caseInsensitiveCompare(word) == .orderedSame
            }, language.rawValue)
            XCTAssertEqual(keyword.value, HelpGlitchBroadcast.pink, language.rawValue)
            for scheme in [ColorScheme.light, .dark] {
                let colors = HelpGlitchHeading.colors(for: effect, scheme: scheme)
                XCTAssertEqual(colors[effect.glitch], keyword.value, language.rawValue)
                XCTAssertNotEqual(colors[heartbeat], keyword.value, language.rawValue)
            }
            let index = HelpSearchIndex(blocks: [block])
            XCTAssertTrue(index.search("glitch-heading").matches.isEmpty)
            for range in [effect.glitch, collapse] {
                let word = String(text[try XCTUnwrap(Range(range, in: text))])
                XCTAssertEqual(index.search(word).matches, [HelpSearchMatch(blockID: block.id, part: .body, range: range)])
            }
            XCTAssertEqual(HelpMarkdownIndex.headings(in: [block]).first?.title, text)
        }
    }

    @MainActor
    func testLocalizedGuidesGlitchKeywordsReplayWithoutChangingText() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let block = try XCTUnwrap(blocks.first { $0.paragraphEffect == .glitchKeywords }, language.rawValue)
            guard case let .paragraph(text) = block.content else { return XCTFail(language.rawValue) }
            let index = HelpSearchIndex(blocks: [block])
            XCTAssertTrue(index.search("glitch-keywords").matches.isEmpty)
            XCTAssertEqual(index.search(text).matches.map(\.part), [.body], language.rawValue)
            let base = HelpGlitchKeywords.colors(in: text, shift: 0)
            let rewind = HelpGlitchKeywords.colors(in: text, shift: -6)
            let forward = HelpGlitchKeywords.colors(in: text, shift: 8)
            XCTAssertEqual(base.count, 8, language.rawValue)
            XCTAssertTrue(base.keys.allSatisfy { Range($0, in: text) != nil })
            XCTAssertEqual(Set(base.keys), Set(rewind.keys))
            XCTAssertEqual(Set(base.keys), Set(forward.keys))
            XCTAssertNotEqual(base, rewind)
            XCTAssertNotEqual(rewind, forward)
            XCTAssertEqual(rewind, HelpGlitchKeywords.colors(in: text, shift: -6))
        }
    }

    func testLocalizedGuidesHaveOneStandaloneGlitchBroadcastBeforeModernTimes() throws {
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

            let broadcast = try XCTUnwrap(blocks.first { block in
                guard case let .chat(messages) = block.content else { return false }
                return messages.first?.role == .glitch
            }, language.rawValue)
            guard case let .chat(messages) = broadcast.content, messages.count == 1,
                  let message = messages.first, message.role == .glitch,
                  case .heading(3, _)? = blocks.dropFirst(broadcast.id + 1).first?.content else {
                XCTFail("Expected a standalone glitch broadcast immediately before the Modern Times level-three heading: \(language.rawValue)")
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

    func testLocalizedRadioCreditsLinkToOriginalVideo() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let channel = "小资历频道 · Bilibili"
        let video = "https://www.bilibili.com/video/BV1JkCez9EVN/"
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let radio = try XCTUnwrap(blocks.first {
                if case .callout(.radio, _) = $0.content { return true }
                return false
            }, language.rawValue)
            let credit = try XCTUnwrap(radio.radioCredit, language.rawValue)
            let text = NSMutableAttributedString(attributedString: HelpInlineText.parse(credit))
            HelpInlineText.embedSymbols(in: text, font: .preferredFont(forTextStyle: .callout), color: .secondaryLabelColor)
            let lines = text.string.split(separator: "\n")
            XCTAssertEqual(lines.count, 2, language.rawValue)
            XCTAssertTrue(lines.first?.hasSuffix("\u{FFFC} \(channel) ↗") == true, language.rawValue)
            let icon = (text.string as NSString).range(of: "\u{FFFC}").location
            guard icon != NSNotFound else { continue }
            let attachment = try XCTUnwrap(text.attribute(.attachment, at: icon, effectiveRange: nil) as? NSTextAttachment)
            XCTAssertFalse(try XCTUnwrap(attachment.image).isTemplate, language.rawValue)
            let iconLink = text.attribute(.link, at: icon, effectiveRange: nil) as? URL
            XCTAssertEqual(iconLink?.absoluteString, video, language.rawValue)
            let range = (text.string as NSString).range(of: channel)
            guard range.location != NSNotFound else { continue }
            let link = text.attribute(.link, at: range.location, effectiveRange: nil) as? URL
            XCTAssertEqual(link?.absoluteString, video, language.rawValue)
            let index = HelpSearchIndex(blocks: [radio])
            XCTAssertEqual(index.search(channel).matches, [
                HelpSearchMatch(blockID: radio.id, part: .item(0), range: range)
            ], language.rawValue)
            XCTAssertTrue(index.search(video).matches.isEmpty, language.rawValue)
        }
    }

    func testLocalizedGuidesKeepHeineStanzasRefrainsAndNoteSearchable() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let poem = try XCTUnwrap(blocks.first { $0.poemNote != nil }, language.rawValue)
            guard case let .poem(text, attribution) = poem.content else {
                return XCTFail("Expected a poem with a historical note: \(language.rawValue)")
            }
            let stanzas = text.components(separatedBy: "\n\n").map { $0.components(separatedBy: "\n") }
            XCTAssertEqual(stanzas.map(\.count), [5, 5, 5, 5, 5], language.rawValue)
            let refrain = try XCTUnwrap(stanzas.first?.last, language.rawValue)
            XCTAssertTrue(refrain.hasPrefix("　　") || refrain.hasPrefix("\u{2003}\u{2003}"), language.rawValue)
            let displayed = HelpBlock.poemStanzas(text)
            for (index, stanza) in displayed.enumerated() {
                XCTAssertEqual(stanza.text.components(separatedBy: "\n"),
                               stanzas[index].map { $0.trimmingCharacters(in: .whitespaces) }, language.rawValue)
            }
            let index = HelpSearchIndex(blocks: [poem])
            XCTAssertEqual(index.search(refrain.trimmingCharacters(in: .whitespaces)).matches.map(\.part),
                           (0..<5).map { .stanza($0) }, language.rawValue)
            XCTAssertEqual(index.search("1844").matches.map(\.part), [.item(0), .item(1)], language.rawValue)
            XCTAssertEqual(index.search("Schlesien").matches.map(\.part), [.item(1)], language.rawValue)
            if language == .system || language == .zhCN {
                XCTAssertEqual(refrain, "　　我们织，我们织！")
                XCTAssertEqual(attribution, "—— 海因里希·海涅 《西里西亚的纺织工人》（1844年）")
                XCTAssertEqual(index.search("一重诅咒").matches.map(\.part), [.stanza(1), .stanza(2), .stanza(3)])
                guard case let .paragraph(next)? = blocks.dropFirst(poem.id + 1).first?.content else {
                    return XCTFail("Expected the closing question after the poem")
                }
                XCTAssertTrue(next.hasPrefix("繁荣是建立在谁上面的？"))
            }
        }
    }

    func testLocalizedGuidesKeepXuLizhiPoemAndTitleSearchable() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in AppLanguage.allCases {
            let (title, author): (String, String) = switch language {
            case .system, .zhCN: ("我咽下一枚铁做的月亮", "许立志")
            case .zhTW: ("我嚥下一枚鐵做的月亮", "許立志")
            case .ja: ("僕は鉄でできた月をひとつ呑み込んだ", "許立志")
            case .ko: ("나는 쇠로 만든 달 하나를 삼켰다", "쉬리즈(許立志)")
            case .en: ("I Swallowed a Moon Made of Iron", "Xu Lizhi (许立志)")
            case .de: ("Ich schluckte einen Mond aus Eisen", "Xu Lizhi (许立志)")
            case .fr: ("J’ai avalé une lune de fer", "Xu Lizhi (许立志)")
            case .esMX: ("Me tragué una luna de hierro", "Xu Lizhi (许立志)")
            case .ptBR: ("Engoli uma lua de ferro", "Xu Lizhi (许立志)")
            case .ru: ("Я проглотил железную луну", "Сюй Личжи (许立志)")
            case .uk: ("Я проковтнув залізний місяць", "Сюй Лічжи (许立志)")
            }
            let poems = HelpMarkdownParser.parse(try loadGuide(language)).filter {
                if case .poem = $0.content { return true }
                return false
            }
            XCTAssertEqual(poems.count, 2, language.rawValue)
            let moon = try XCTUnwrap(poems.last, language.rawValue)
            guard case let .poem(text, attribution) = moon.content else { continue }
            let lines = text.components(separatedBy: "\n")
            XCTAssertEqual(lines.count, 10, language.rawValue)
            XCTAssertFalse(lines.contains(""), language.rawValue)
            XCTAssertEqual(lines.first?.lowercased(), title.lowercased(), language.rawValue)
            let credit = attribution.components(separatedBy: "\n")
            XCTAssertEqual(credit.count, 2, language.rawValue)
            XCTAssertTrue(credit.first?.hasPrefix("—— \(author)") == true, language.rawValue)
            XCTAssertTrue(credit.first?.contains(title) == true, language.rawValue)
            XCTAssertTrue(credit.last?.contains("2013") == true, language.rawValue)
            let index = HelpSearchIndex(blocks: [moon])
            XCTAssertEqual(index.search(title).matches.map(\.part), [.body, .item(0)], language.rawValue)
            XCTAssertEqual(index.search(author).matches.map(\.part), [.item(0)], language.rawValue)
            XCTAssertEqual(index.search("2013").matches.map(\.part), [.item(0)], language.rawValue)
        }
    }

    func testLocalizedGuidesKeepRoyMonologueRainStillAndPoemInSeparateEndings() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let original = "I've seen things you people wouldn't believe. Attack ships on fire off the shoulder of Orion. "
            + "I watched C-beams glitter in the dark near the Tannhäuser Gate. "
            + "All those moments will be lost in time, like tears in rain. Time to die."
        let videoName = "Roy Batty.mp4"
        let video = try XCTUnwrap(L10n.resource("Help/videos/\(videoName)"))
        XCTAssertTrue(video.isFileURL && FileManager.default.isReadableFile(atPath: video.path))

        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let sections = try XCTUnwrap(HelpMarkdownIndex.outline(in: blocks).last?.children, language.rawValue)
            let endingTwo = try XCTUnwrap(sections.dropLast(3).last, language.rawValue)
            let endingThree = try XCTUnwrap(sections.dropLast(2).last, language.rawValue)
            let endingFour = try XCTUnwrap(sections.dropLast().last, language.rawValue)
            let credits = try XCTUnwrap(sections.last, language.rawValue)
            XCTAssertEqual(credits.heading.level, 3, language.rawValue)
            let endingTwoBody = blocks[(endingTwo.id + 1)..<endingThree.id]
            let endingThreeBody = blocks[(endingThree.id + 1)..<endingFour.id]
            let endingFourBody = blocks[(endingFour.id + 1)..<credits.id]
            let creditParagraphs = blocks.dropFirst(credits.id + 1).compactMap { block -> String? in
                guard case let .paragraph(text) = block.content else { return nil }
                return text
            }
            XCTAssertTrue(creditParagraphs.contains { $0.contains("MIT") }, language.rawValue)
            let contact = HelpInlineText.parse(try XCTUnwrap(creditParagraphs.last, language.rawValue))
            var links: [String] = []
            contact.enumerateAttribute(.link, in: NSRange(location: 0, length: contact.length)) { value, _, _ in
                if let url = value as? URL { links.append(url.absoluteString) }
            }
            XCTAssertTrue(links.contains("mailto:hoochanlon@outlook.com"), language.rawValue)
            let videoBlock = try XCTUnwrap(endingTwoBody.last, language.rawValue)
            guard case let .monologue(monologue) = videoBlock.content else {
                XCTFail("Expected ending 2 to end with a monologue immediately before ending 3: \(language.rawValue)")
                continue
            }
            let videoCaption = try XCTUnwrap(videoBlock.imageCaption, language.rawValue)
            let videoLines = videoCaption.split(separator: "\n")
            XCTAssertEqual(videoLines.count, 2, language.rawValue)
            XCTAssertTrue(videoLines.last?.contains("1982") == true, language.rawValue)
            let videoIndex = HelpSearchIndex(blocks: [videoBlock])
            XCTAssertEqual(videoIndex.search("1982").matches.map(\.part), [.item(1)], language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertTrue(videoCaption.contains("雷德利·斯科特执导的电影《银翼杀手》"), language.rawValue)
            }
            guard case let .image(still, _)? = endingThreeBody.last?.content,
                  still == Self.cyberpunkImage(29) else {
                XCTFail("Expected ending 3 to close with the Blade Runner 2049 still: \(language.rawValue)")
                continue
            }
            let caption = try XCTUnwrap(endingThreeBody.last?.imageCaption, language.rawValue)
            let lines = caption.split(separator: "\n")
            XCTAssertEqual(lines.count, 2, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(lines.first, "一场雨的错觉，抵不过无法交换的感知边界。", language.rawValue)
            }
            for (paragraphs, count) in [
                (endingTwoBody.dropLast(), 3), (endingThreeBody.dropLast(), 6), (endingFourBody.dropLast(2), 4)
            ] {
                XCTAssertEqual(paragraphs.count, count, language.rawValue)
                XCTAssertTrue(paragraphs.allSatisfy { block in
                    guard case let .paragraph(text) = block.content else { return false }
                    return !text.isEmpty && !block.revealOnHover
                }, language.rawValue)
            }
            guard case let .image(xiangzi, alt)? = endingFourBody.dropLast().last?.content,
                  xiangzi == Self.cyberpunkImage(30),
                  case let .poem(text, attribution)? = endingFourBody.last?.content else {
                XCTFail("Expected ending 4 to close with the Xiangzi image and poem: \(language.rawValue)")
                continue
            }
            if language == .zhCN || language == .system {
                XCTAssertEqual(text, """
                我咽下一枚铁做的月亮
                他们把它叫做螺丝
                我咽下这工业的废水，失业的订单
                那些低于机台的青春早早夭亡
                我咽下奔波，咽下流离失所
                咽下人行天桥，咽下长满水锈的生活
                我再咽不下了
                所有我曾经咽下的
                现在都从喉咙汹涌而出
                在祖国的领土上铺成一首耻辱的诗
                """, language.rawValue)
                XCTAssertEqual(attribution, "—— 许立志 《我咽下一枚铁做的月亮》\n写于2013年12月19日", language.rawValue)
            }
            XCTAssertFalse(alt.isEmpty, language.rawValue)
            XCTAssertTrue(endingFour.heading.title.hasSuffix(alt), language.rawValue)
            XCTAssertEqual(monologue.original, original, language.rawValue)
            XCTAssertEqual(monologue.attribution, "—— Roy Batty", language.rawValue)
            XCTAssertEqual(monologue.videoName, videoName, language.rawValue)
            if language == .en {
                XCTAssertNil(monologue.translation, language.rawValue)
            } else {
                let translation = try XCTUnwrap(monologue.translation, language.rawValue)
                XCTAssertFalse(translation.label.isEmpty, language.rawValue)
                XCTAssertFalse(translation.text.isEmpty, language.rawValue)
            }
        }
    }

    func testPackagedStandardGuideKeepsOnlyRegularChaptersAndTheirMedia() throws {
        let macOS = try TestPaths.macOS
        let source = macOS.appendingPathComponent("Sources/Nigate/Resources/Help")
        let fm = FileManager.default
        let target = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: target) }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = ["swift", macOS.appendingPathComponent("Scripts/package-standard-guide.swift").path,
                             source.path, target.path]
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)

        var expected = Set<String>()
        let guides = try fm.contentsOfDirectory(atPath: source.path).filter { $0.hasSuffix(".md") }
        XCTAssertEqual(guides.count, AppLanguage.allCases.count)
        for name in guides {
            expected.insert(name)
            let original = try String(contentsOf: source.appendingPathComponent(name), encoding: .utf8)
            let text = try String(contentsOf: target.appendingPathComponent(name), encoding: .utf8)
            let special = try XCTUnwrap(original.range(of: "\n## ", options: .backwards), name)
            XCTAssertEqual(text, String(original[..<special.upperBound].dropLast(3)), name)
            let blocks = HelpMarkdownParser.parse(text)
            XCTAssertEqual(HelpMarkdownIndex.outline(in: blocks).count, 7, name)
            for block in blocks {
                switch block.content {
                case let .image(path, _): expected.insert(path)
                case let .carousel(slides), let .flashbackCarousel(slides), let .imageRow(slides), let .imageGrid(slides):
                    expected.formUnion(slides.map(\.name))
                case let .monologue(item): expected.insert("videos/\(item.videoName)")
                default: break
                }
            }
        }
        let files = try fm.subpathsOfDirectory(atPath: target.path).filter { !["images", "videos"].contains($0) }
        XCTAssertEqual(Set(files), expected)
    }

    @MainActor
    func testCyberpunkReadingAdvisoryPrecedesFirstSectionAndWrapsBadges() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let names = ["16-plus", "violence", "blood", "sexual-themes", "bad-language", "distress", "substances", "flashing-lights"]
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let chapter = try XCTUnwrap(HelpMarkdownIndex.outline(in: blocks).last)
            let firstSection = try XCTUnwrap(chapter.children.first?.heading)
            let intro = Array(blocks[(chapter.heading.blockID + 1)..<firstSection.blockID])
            guard intro.count == 1, case let .advisory(advisory) = intro[0].content else {
                return XCTFail("特别篇开场应为一张完整的阅读警告面板：\(language.rawValue)")
            }
            if language == .system || language == .zhCN {
                XCTAssertEqual(firstSection.title, "用「赛博义眼」换肤")
                XCTAssertEqual(advisory.title, "阅读提示")
                XCTAssertEqual(advisory.summary, "本篇含有暴力与流血场景、死亡描写、性暗示及粗俗语言，部分内容涉及精神崩溃、自杀暗示与成瘾性物质滥用，可能引起不适。")
                XCTAssertEqual(advisory.warningTitle, "光敏性警告")
                XCTAssertEqual(advisory.warning, "部分画面含有快速闪烁效果，请对光刺激敏感的读者谨慎观看。")
                XCTAssertEqual(advisory.recommendation, "建议年满 16 岁阅读。")
            }
            let slides = advisory.badges
            XCTAssertEqual(slides.first?.alt, "16+")
            XCTAssertTrue(slides.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            XCTAssertEqual(slides.map(\.name), names.map { "images/cyberpunk2027/ratings/rating-\($0).svg" })
            let images = HelpImageLayout.previewImages(slides.map { HelpImageLayout.url(for: $0.name) })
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
    func testCyberpunkWordmarkKeepsHeadingTextAndFitsGuideWidths() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        XCTAssertNil(HelpCyberpunkHeading(source: "特别篇：赛博朋克 2028", highlights: .init()))
        XCTAssertNil(HelpCyberpunkHeading(source: "特別篇：電馭叛客 2028", highlights: .init()))
        XCTAssertNil(HelpCyberpunkHeading(source: "Special Feature: Cyberpunk 2028", highlights: .init()))
        XCTAssertNil(HelpCyberpunkHeading(source: "Other: Cyberpunk 2027", highlights: .init()))

        var images: [AppLanguage: NSImage] = [:]
        for language in AppLanguage.allCases {
            let guide = HelpMarkdownParser.parse(try loadGuide(language))
            let title = try XCTUnwrap(HelpMarkdownIndex.outline(in: guide).last?.heading.title)
            for width: CGFloat in [740, 320] {
                images[language] = try checkCyberpunkWordmark(title: title, width: width)
            }
        }
        let simplified = try XCTUnwrap(images[.zhCN])
        let traditional = try XCTUnwrap(images[.zhTW])
        let english = try XCTUnwrap(images[.en])
        XCTAssertFalse(simplified === english)
        XCTAssertFalse(traditional === simplified)
        XCTAssertFalse(traditional === english)
        for (language, image) in images {
            let expected = switch language {
            case .system, .zhCN: simplified
            case .zhTW: traditional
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
            case .system, .zhCN: "特别篇：赛博朋克 2027"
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
            let expectedSectionCount = 12
            XCTAssertEqual(sections.map(\.level), Array(repeating: 3, count: expectedSectionCount), language.rawValue)
            guard sections.count == expectedSectionCount else { continue }
            for (number, section) in zip(1...4, sections.dropLast().suffix(4)) {
                XCTAssertTrue(section.title.contains(String(number)), language.rawValue)
            }
            func sectionBody(_ index: Int) -> ArraySlice<HelpBlock> {
                blocks[(sections[index].blockID + 1)..<sections[index + 1].blockID]
            }
            var modernTimes = sectionBody(5).makeIterator()
            guard case .paragraph? = modernTimes.next()?.content,
                  case .paragraph? = modernTimes.next()?.content,
                  case let .image(still, stillAlt)? = modernTimes.next()?.content,
                  still == Self.cyberpunkImage(15), !stillAlt.isEmpty,
                  case let .paragraph(introText)? = modernTimes.next()?.content, !introText.isEmpty,
                  case let .image(bladeRunner, _)? = modernTimes.next()?.content,
                  bladeRunner == Self.cyberpunkImage(16) else {
                XCTFail("Expected two paragraphs and the Modern Times still before the Blade Runner introduction and image: \(language.rawValue)")
                continue
            }
            guard let question = modernTimes.next(), case let .paragraph(text) = question.content,
                  !text.isEmpty, modernTimes.next() == nil else {
                XCTFail("Expected one paragraph between the Blade Runner caption and the next heading: \(language.rawValue)")
                continue
            }
            XCTAssertNotNil(blocks[question.id - 1].imageCaption, language.rawValue)
            XCTAssertEqual(blocks.filter(\.revealOnHover).map(\.id), [question.id], language.rawValue)
            let markers = markdown.split(separator: "\n").filter { $0 == "<!-- reveal-on-hover -->" }
            XCTAssertEqual(markers.count, 1, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(sections.map(\.title), [
                    "用「赛博义眼」换肤", "夜之城电台（ニガテ）", "武侍乐队（般若鬼面，边缘之怒）",
                    "现实中的大卫与露西", "功绩社会的赛博精神病", "摩登时代与赛博朋克",
                    "边缘行者大卫·马丁内斯", "结局1：烈焰燃烧荒坂塔", "结局2：雨中泪水独白",
                    "结局3：宿命，第一人称的既定事实", "结局4：我们都有光明的未来", "图像来源与致谢"
                ], language.rawValue)
                XCTAssertTrue(introText.hasPrefix("K 刚失去虚拟伴侣 Joi。"), language.rawValue)
                XCTAssertTrue(introText.contains("落在我脸上的雪是真的"), language.rawValue)
                XCTAssertTrue(introText.hasSuffix("我是真的我自己。"), language.rawValue)
            }
            for section in sections[1...2] {
                let shortTitle = section.title.prefix { !"（(:".contains($0) }.trimmingCharacters(in: .whitespaces)
                XCTAssertEqual(section.outlineTitle, shortTitle, language.rawValue)
                XCTAssertNotEqual(section.title, shortTitle, language.rawValue)
            }
            let skin = blocks[sections[0].blockID..<sections[1].blockID]
            let radio = sectionBody(1)
            let samurai = sectionBody(2)
            let realLife = sectionBody(3)
            let outside = realLife.prefix(4)
            let story = realLife.dropFirst(4)
            let davidHeadings = outline[7].children[6].children.map(\.heading)
            XCTAssertEqual(davidHeadings.map(\.level), [4, 4], language.rawValue)
            guard davidHeadings.count == 2 else { continue }
            if language == .system || language == .zhCN {
                XCTAssertEqual(davidHeadings.map(\.title), ["大卫的一生", "致敬夜之城最年轻的传奇"], language.rawValue)
            }
            let david = blocks[(davidHeadings[0].blockID + 1)..<davidHeadings[1].blockID]
            let tribute = blocks[(davidHeadings[1].blockID + 1)..<sections[7].blockID]
            let tributeImage = try XCTUnwrap(tribute.first { block in
                guard case let .image(name, _) = block.content else { return false }
                return name == Self.davidTributeImage
            }, language.rawValue)
            XCTAssertEqual(tributeImage.crossfadeImages, [Self.davidSandevistanImage], language.rawValue)
            let credit = HelpInlineText.parse(try XCTUnwrap(tributeImage.imageCaption, language.rawValue))
            let video = "《赛博朋克：边缘行者》官方 MV"
            let captionLines = credit.string.components(separatedBy: "\n")
            XCTAssertEqual(captionLines.count, 2, language.rawValue)
            XCTAssertTrue(captionLines.first?.contains("Manus") == true, language.rawValue)
            XCTAssertTrue(captionLines.last?.contains(video) == true, language.rawValue)
            let titleRange = try XCTUnwrap(credit.string.range(of: video), language.rawValue)
            let link = credit.attribute(.link, at: NSRange(titleRange, in: credit.string).location, effectiveRange: nil) as? URL
            let bgm = "(BGM: I Really Want to Stay At Your House)"
            let bgmRange = try XCTUnwrap(credit.string.range(of: bgm), language.rawValue)
            XCTAssertNil(credit.attribute(.link, at: NSRange(bgmRange, in: credit.string).location, effectiveRange: nil), language.rawValue)
            XCTAssertEqual(link?.absoluteString, "https://www.bilibili.com/video/BV1LB4y1E7iD", language.rawValue)

            guard let couple = tribute.last, case let .image(path, alt) = couple.content else {
                XCTFail("Expected Lucy and David’s crossfade to close the tribute: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(path, Self.moonBraindanceImage, language.rawValue)
            XCTAssertEqual(couple.crossfadeImages, [Self.moonlitKissImage, Self.lucyOnMoonImage], language.rawValue)
            XCTAssertFalse(alt.isEmpty, language.rawValue)
            let lucyCredit = HelpInlineText.parse(try XCTUnwrap(couple.imageCaption, language.rawValue))
            let lucyLines = lucyCredit.string.split(separator: "\n")
            XCTAssertEqual(lucyLines.count, 4, language.rawValue)
            let episodeCredit = try XCTUnwrap(lucyLines.dropFirst(2).first, language.rawValue)
            XCTAssertEqual(episodeCredit.split(whereSeparator: { !$0.isNumber }), ["2", "10"], language.rawValue)
            XCTAssertTrue(lucyLines.last?.contains("瓶子君152") == true, language.rawValue)
            let author = try XCTUnwrap(lucyCredit.string.range(of: "瓶子君152"), language.rawValue)
            XCTAssertNil(lucyCredit.attribute(.link, at: 0, effectiveRange: nil), language.rawValue)
            let authorIndex = NSRange(author, in: lucyCredit.string).location
            let lucyLink = lucyCredit.attribute(.link, at: authorIndex, effectiveRange: nil) as? URL
            XCTAssertEqual(lucyLink?.absoluteString, "https://www.bilibili.com/video/BV1xpX5BEEE7", language.rawValue)

            let cyberpsychosis = sectionBody(4)
            let broadcasts = blocks.compactMap { block -> Int? in
                guard case let .callout(.radio, text) = block.content else { return nil }
                XCTAssertTrue(text.contains("\n\n"), language.rawValue)
                return block.id
            }
            XCTAssertEqual(broadcasts, [sections[1].blockID + 1], language.rawValue)
            XCTAssertFalse(radio.isEmpty, language.rawValue)
            guard let carousel = samurai.first, case let .flashbackCarousel(frames) = carousel.content else {
                XCTFail("Expected a SAMURAI flashback carousel after the radio section: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(frames.map(\.name), (2...6).map { Self.cyberpunkImage($0) }, language.rawValue)
            XCTAssertTrue(frames.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            let carouselIndex = HelpSearchIndex(blocks: [carousel])
            for source in ["2077", "Night City Stories"] {
                XCTAssertEqual(carouselIndex.search(source).matches.map(\.part), [.item(frames.count)], language.rawValue)
            }
            XCTAssertEqual(samurai.dropFirst().count, 4, language.rawValue)
            XCTAssertTrue(samurai.dropFirst().allSatisfy { block in
                guard case let .paragraph(text) = block.content else { return false }
                return text.hasPrefix("**") && text.dropFirst(2).contains("** ")
            }, language.rawValue)
            guard case let .paragraph(keywords)? = cyberpsychosis.first?.content, !keywords.isEmpty,
                  let exchange = cyberpsychosis.dropFirst().first,
                  case let .chat(bubbles) = exchange.content,
                  let titleBlock = cyberpsychosis.dropFirst(2).first,
                  case let .paragraph(shatterTitle) = titleBlock.content, !shatterTitle.isEmpty,
                  case let .image(glitchImage, _)? = cyberpsychosis.dropFirst(3).first?.content,
                  glitchImage == Self.cyberpunkImage(14),
                  case let .chat(broadcast)? = cyberpsychosis.last?.content,
                  broadcast.map(\.role) == [.glitch] else {
                XCTFail("Expected keywords, glitch bubbles, a shattering title, the cyberninja image and a final glitch broadcast: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(blocks.filter { $0.paragraphEffect == .glitchKeywords }.map(\.id),
                           [exchange.id - 1], language.rawValue)
            XCTAssertEqual(blocks.filter { $0.paragraphEffect == .shatter }.map(\.id), [titleBlock.id], language.rawValue)
            XCTAssertNotNil(titleBlock.shatterIntro, language.rawValue)
            if language == .zhCN || language == .system || language == .zhTW {
                let cue = titleBlock.shatterIntro.map { (shatterTitle as NSString).substring(with: $0.words[2]) }
                XCTAssertEqual(cue, language == .zhTW ? "破滅的" : "破灭的", language.rawValue)
            }
            let titleIndex = HelpSearchIndex(blocks: [titleBlock])
            XCTAssertTrue(titleIndex.search("<!-- shatter").matches.isEmpty, language.rawValue)
            XCTAssertEqual(titleIndex.search(shatterTitle).matches.map(\.part), [.body], language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(shatterTitle, "巨献梦想破灭的泡影之城", language.rawValue)
                XCTAssertEqual(keywords, "窒息，绝望，崩溃，疯癫，瞩目，赛博精神病，无差别，杀杀杀！", language.rawValue)
            }
            XCTAssertEqual(bubbles.map(\.role), [.glitchLeft, .glitchRight], language.rawValue)
            XCTAssertEqual(bubbles.map(\.id), [0, 1], language.rawValue)
            guard let left = bubbles.first, let right = bubbles.last else { continue }
            let leftLines = left.text.components(separatedBy: "\n")
            let rightLines = right.text.components(separatedBy: "\n")
            XCTAssertEqual(leftLines.count, 5, language.rawValue)
            let middle = Array(leftLines.dropFirst().dropLast())
            XCTAssertTrue(middle.allSatisfy { $0.contains(where: \.isLetter) }, language.rawValue)
            XCTAssertEqual(leftLines, ["@#$%^&*+(!"] + middle + ["!?@#￥%&×"], language.rawValue)
            XCTAssertEqual(rightLines.count, 10, language.rawValue)
            XCTAssertEqual(rightLines.first, "!?@#￥%&×", language.rawValue)
            XCTAssertEqual(rightLines.last, ".......", language.rawValue)
            XCTAssertTrue(rightLines.dropFirst().dropLast().allSatisfy { $0.contains(where: \.isLetter) }, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(middle, ["别再沉默，也是在救我。", "求别再救我，请别定义我。", "那不算什么，你会明白的。"])
                XCTAssertEqual(rightLines, [
                    "!?@#￥%&×", "我没坏！我还能继续工作！", "KPI！加班！再来！再来！",
                    "给我再来一罐咖啡因，一口尼古丁！", "哈哈哈……这次我在顶端了吗？",
                    "别动……你脸上他妈的有个红框！", "全是！全是！全是！", "……妈？你怎么也在这里？",
                    "我妈是……我是谁？....啊啊啊", "......."
                ], language.rawValue)
            }
            let bubbleIndex = HelpSearchIndex(blocks: [exchange])
            for (bubble, lines) in [(left, leftLines), (right, rightLines)] {
                let playback = (0..<(lines.count * 2)).map { bubble.glitchLine(at: $0, highlights: .init()).text }
                XCTAssertEqual(playback, lines + lines, language.rawValue)
                for line in lines {
                    let results = bubbleIndex.search(line)
                    let expected: [HelpTextPart] = line == "!?@#￥%&×" ? [.item(0), .item(1)] : [.item(bubble.id)]
                    XCTAssertEqual(results.matches.map(\.part), expected, language.rawValue)
                    let current = results.matches.first { $0.part == .item(bubble.id) }
                    let highlights = results.highlights(blockID: exchange.id, part: .item(bubble.id), current: current)
                    let displayed = bubble.glitchLine(at: 0, highlights: highlights)
                    XCTAssertEqual(displayed.text, line, language.rawValue)
                    let range = NSRange(location: 0, length: line.utf16.count)
                    XCTAssertEqual(displayed.highlights, HelpTextHighlights(ranges: [range], current: range), language.rawValue)
                }
            }
            let finale = sectionBody(7)
            guard finale.count == 4, case .paragraph = finale[finale.startIndex].content,
                  case .poem = finale[finale.startIndex + 1].content,
                  case .paragraph = finale[finale.startIndex + 2].content else {
                XCTFail("Expected the weavers’ poem between the two paragraphs of ending 1: \(language.rawValue)")
                continue
            }
            for (paragraphs, count) in [
                (outside.dropLast(), 3), (david.dropLast(), 3),
                (cyberpsychosis.dropFirst(4).dropLast(), 3)
            ] {
                XCTAssertEqual(paragraphs.count, count, language.rawValue)
                XCTAssertTrue(paragraphs.allSatisfy { block in
                    guard case let .paragraph(text) = block.content else { return false }
                    return !text.isEmpty
                }, language.rawValue)
            }
            func assertImageGroup(_ section: ArraySlice<HelpBlock>, names: [String], grid: Bool) throws {
                let row = try XCTUnwrap(section.last, language.rawValue)
                let slides: [HelpSlide]
                if grid {
                    guard case let .imageGrid(value) = row.content else {
                        XCTFail("Expected an image grid ending with \(names): \(language.rawValue)")
                        return
                    }
                    slides = value
                } else {
                    guard case let .imageRow(value) = row.content else {
                        XCTFail("Expected an image row ending with \(names): \(language.rawValue)")
                        return
                    }
                    slides = value
                }
                XCTAssertEqual(slides.map(\.name), names, language.rawValue)
                XCTAssertTrue(slides.allSatisfy { $0.alt.isEmpty }, language.rawValue)
            }
            try assertImageGroup(outside, names: Self.outsideImages, grid: false)
            try assertImageGroup(david, names: Self.davidLifeGrid, grid: true)
            if language == .system || language == .zhCN {
                guard case let .paragraph(legend)? = david.dropLast().last?.content else {
                    XCTFail("Expected the Afterlife paragraph immediately before David’s grid")
                    continue
                }
                XCTAssertEqual(legend, "在夜之城没有活着的传奇。所有传奇的终点，名字会化作来生酒单上一杯特调，供路过的人点单、啜饮。")
                XCTAssertEqual(david.last?.imageCaption, "图文来源与致谢", language.rawValue)
                XCTAssertEqual(david.last?.footnoteGroups.first, "动画截图均出自《赛博朋克：边缘行者》", language.rawValue)
            }
            guard let ending = finale.last, case let .flashbackCarousel(endingSlides) = ending.content else {
                XCTFail("Expected a flashback carousel at the end of ending 1: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(endingSlides.map(\.name), Self.endingOneSlides, language.rawValue)
            XCTAssertTrue(endingSlides.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            let endingCredit = try XCTUnwrap(ending.imageCaption, language.rawValue)
            XCTAssertTrue(endingCredit.contains("2020") && endingCredit.contains("2.5"), language.rawValue)
            if language == .zhCN || language == .system {
                let index = HelpSearchIndex(blocks: [ending])
                for (position, query) in ["强尼·银手", "破灭", "泡影"].enumerated() {
                    XCTAssertEqual(index.search(query).matches.map(\.part), [.item(position)], language.rawValue)
                }
            }
            guard case let .image(skinImage, "")? = skin.last?.content, skinImage == Self.cyberpunkImage(1),
                  case let .chat(messages)? = story.first?.content,
                  case let .imageRow(storyImages)? = story.dropFirst().first?.content else {
                XCTFail("Expected the skin screenshot, then a chat and an image row: \(language.rawValue)")
                continue
            }
            let backgroundCredit = try XCTUnwrap(skin.last?.imageCaption, language.rawValue)
            XCTAssertTrue(backgroundCredit.contains("{icon:bilibili}"), language.rawValue)
            let creditText = HelpInlineText.parse(backgroundCredit)
            let source = try XCTUnwrap(creditText.string.range(of: "@保安队长叶大宝"), language.rawValue)
            let sourceIndex = NSRange(source, in: creditText.string).location
            let sourceURL = creditText.attribute(.link, at: sourceIndex, effectiveRange: nil) as? URL
            XCTAssertEqual(sourceURL?.absoluteString, "https://www.bilibili.com/video/BV1pSkmzYE1e", language.rawValue)
            XCTAssertEqual(story.count, 3, language.rawValue)
            XCTAssertEqual(storyImages.map(\.name), Self.storyImageRow, language.rawValue)
            guard case let .image(cover, "")? = story.last?.content else {
                XCTFail("Expected a standalone image at the end of the real-life section: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(cover, Self.cyberpunkImage(13), language.rawValue)
            XCTAssertTrue(storyImages.allSatisfy { $0.alt.isEmpty }, language.rawValue)
            XCTAssertEqual(messages.map(\.role), [.left, .right, .system], language.rawValue)
            XCTAssertTrue(messages.allSatisfy { !$0.text.isEmpty && !$0.text.contains("[!CHAT-") }, language.rawValue)
        }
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

    func testLocalizedGuidesKeepImageCaptionYearsAndSources() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let expected = [
            (Self.cyberpunkImage(14), ["2077", "CD Projekt Red"], ["2020", "CD Projekt Red"]),
            (Self.cyberpunkImage(15), ["1936"], ["1936"]),
            (Self.cyberpunkImage(16), ["2049", "2017"], ["2017"]),
            (Self.cyberpunkImage(29), ["2049", "2017"], ["2017"])
        ]
        XCTAssertEqual(AppLanguage.allCases.count, 12)
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let images = blocks.filter { block in
                guard block.imageCaption != nil, case let .image(name, _) = block.content else { return false }
                return expected.contains { $0.0 == name }
            }
            XCTAssertEqual(images.count, expected.count, language.rawValue)
            for (block, (name, fragments, queries)) in zip(images, expected) {
                guard case let .image(path, alt) = block.content else {
                    return XCTFail("Expected caption on a single image: \(language.rawValue)")
                }
                XCTAssertEqual(path, name, language.rawValue)
                XCTAssertEqual(alt.isEmpty, path == Self.cyberpunkImage(14), "\(language.rawValue): \(path)")
                let caption = try XCTUnwrap(block.imageCaption, language.rawValue)
                for fragment in fragments {
                    XCTAssertTrue(caption.contains(fragment), "\(language.rawValue): \(name) missing \(fragment)")
                }
                let index = HelpSearchIndex(blocks: [block])
                for query in queries {
                    XCTAssertEqual(index.search(query).matches.map(\.part), [.item(0)], language.rawValue)
                }
            }
        }
    }

    func testLocalizedGuidesShareTheSameHelpImages() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let standardImages = (1...22).map { $0 == 9 ? "images/9.gif" : "images/\($0).jpg" }
        let diskSlides = (19...22).map { "images/\($0).jpg" }
        let specialImages = (1...25).map { Self.cyberpunkImage($0) }
            + [Self.davidTributeImage, Self.davidSandevistanImage]
            + [Self.moonBraindanceImage, Self.moonlitKissImage, Self.lucyOnMoonImage]
            + (26...30).map { Self.cyberpunkImage($0) }
        let expected = standardImages + specialImages

        for language in AppLanguage.allCases {
            let markdown = try loadGuide(language)
            let carouselStart = "<!-- flashback-carousel -->\n<img src=\"\(Self.cyberpunkImage(2))\" alt=\""
            XCTAssertTrue(markdown.contains(carouselStart), language.rawValue)
            let blocks = HelpMarkdownParser.parse(markdown)
            let names = blocks.flatMap { block -> [String] in
                switch block.content {
                case let .image(name, _): return [name] + block.crossfadeImages
                case let .carousel(slides), let .flashbackCarousel(slides), let .imageRow(slides), let .imageGrid(slides):
                    return slides.map(\.name)
                default: return []
                }
            }
            XCTAssertEqual(names, expected, language.rawValue)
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
            XCTAssertEqual(slides.map(\.name), diskSlides, language.rawValue)
            XCTAssertTrue(slides.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            for key in ["help.previousImage", "help.nextImage", "help.zoomImage", "help.openInPreview"] {
                XCTAssertNotEqual(L10n.t(key), key, language.rawValue)
            }
        }

        for name in expected {
            let url = try XCTUnwrap(HelpImageLayout.url(for: name), name)
            XCTAssertTrue(url.path.hasSuffix("/Help/\(name)"), name)
            XCTAssertNotNil(NSImage(contentsOf: url), name)
        }
    }
}
