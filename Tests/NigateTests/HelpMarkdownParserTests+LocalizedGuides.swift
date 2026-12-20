import AppKit
import AVFoundation
import SwiftUI
import XCTest
@testable import Nigate

private final class HelpWheelResponder: NSResponder {
    private(set) var events: [NSEvent] = []

    override func scrollWheel(with event: NSEvent) {
        events.append(event)
    }
}

private final class HelpArticleScrollView: NSScrollView {
    private(set) var events: [NSEvent] = []

    override func scrollWheel(with event: NSEvent) {
        events.append(event)
        super.scrollWheel(with: event)
    }
}

@MainActor
private func helpWheel(_ units: CGScrollEventUnit, y: Int32, x: Int32 = 0,
                       at screenPoint: NSPoint? = nil) throws -> NSEvent {
    let event = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: units,
                                      wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0))
    if let screenPoint {
        let top = try XCTUnwrap(NSScreen.screens.first).frame.maxY
        event.location = CGPoint(x: screenPoint.x, y: top - screenPoint.y)
    }
    return try XCTUnwrap(NSEvent(cgEvent: event))
}

// 合成滚轮没有目标窗口。仅在进程内入队、取出，让 hitTest 读到真实的 currentEvent。
@MainActor
private func makeCurrent(_ event: NSEvent) throws -> NSEvent {
    NSApp.postEvent(event, atStart: true)
    return try XCTUnwrap(NSApp.nextEvent(matching: NSEvent.EventTypeMask(type: event.type),
                                         until: Date(timeIntervalSinceNow: 0.5),
                                         inMode: .default, dequeue: true))
}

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
        let ext = number == 12 ? "gif" : "jpg"
        return "images/cyberpunk2027/2027-\(String(format: "%02d", number)).\(ext)"
    }

    private static let davidLifeGrid = [11, 12, 13, 14, 15, 16, 22, 23, 24].map { cyberpunkImage($0) }

    func testImageGridRowsKeepReadingOrderAndAtMostThreeImagesPerRow() {
        XCTAssertEqual(HelpImageLayout.gridRows(for: 3), [0..<2, 2..<3])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 5), [0..<3, 3..<5])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 6), [0..<3, 3..<6])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 7), [0..<3, 3..<5, 5..<7])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 9), [0..<3, 3..<6, 6..<9])
    }

    func testLocalizedGuidesUseOneNineImageGridAtTheEndOfDavidsLife() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in AppLanguage.allCases {
            let markdown = try loadGuide(language)
            XCTAssertEqual(markdown.components(separatedBy: Self.cyberpunkImage(16)).count - 1, 1, language.rawValue)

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

    func testLocalizedDavidGridCreditsKeepOriginalNamesLinksAndSearchRanges() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let sharer = "@不寻轨迹的风"
        let poet = "@不世出的作词家"
        let title = "赛博朋克：大卫，你太依赖“使俺胃舒坦”了"
        let video = "https://www.bilibili.com/video/BV1A3yNzjEVt"
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language))
            let grid = try XCTUnwrap(blocks.first {
                if case .imageGrid = $0.content { return true }
                return false
            }, language.rawValue)
            let credit = try XCTUnwrap(grid.imageCaption, language.rawValue)
            let text = NSMutableAttributedString(attributedString: HelpInlineText.parse(credit))
            HelpInlineText.embedSymbols(in: text, font: .preferredFont(forTextStyle: .callout), color: .secondaryLabelColor)
            let lines = text.string.components(separatedBy: "\n")
            XCTAssertEqual(lines.count, 2, language.rawValue)
            XCTAssertTrue(lines.first?.contains(sharer) == true, language.rawValue)
            XCTAssertTrue(lines.first?.contains(poet) == true, language.rawValue)
            XCTAssertTrue(lines.last?.contains(title) == true, language.rawValue)

            let index = HelpSearchIndex(blocks: [grid])
            let part = HelpTextPart.item(Self.davidLifeGrid.count)
            for (label, destination) in [(sharer, "https://space.bilibili.com/1771250514"),
                                         (poet, "https://space.bilibili.com/398389415"),
                                         ("\u{FFFC}", video), (title, video)] {
                let range = (text.string as NSString).range(of: label)
                guard range.location != NSNotFound else {
                    XCTFail("Missing \(label): \(language.rawValue)")
                    continue
                }
                let link = text.attribute(.link, at: range.location, effectiveRange: nil) as? URL
                XCTAssertEqual(link?.absoluteString, destination, language.rawValue)
                XCTAssertTrue(index.search(destination).matches.isEmpty, language.rawValue)
                if label == "\u{FFFC}" { continue }
                let result = index.search(label)
                let match = HelpSearchMatch(blockID: grid.id, part: part, range: range)
                XCTAssertEqual(result.matches, [match], language.rawValue)
                XCTAssertEqual(result.highlights(blockID: grid.id, part: part, current: match).current, range, language.rawValue)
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
            XCTAssertTrue(attribution.hasPrefix("—— \(author)"), language.rawValue)
            XCTAssertTrue(attribution.contains(title), language.rawValue)
            let index = HelpSearchIndex(blocks: [moon])
            XCTAssertEqual(index.search(title).matches.map(\.part), [.body, .item(0)], language.rawValue)
            XCTAssertEqual(index.search(author).matches.map(\.part), [.item(0)], language.rawValue)
        }
    }

    func testLocalizedGuidesPlaceEndingThreeImmediatelyAfterRoyBattyMonologue() throws {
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
            let second = try XCTUnwrap(sections.dropLast(2).last, language.rawValue)
            let third = try XCTUnwrap(sections.dropLast().last, language.rawValue)
            let credits = try XCTUnwrap(sections.last, language.rawValue)
            XCTAssertEqual(credits.heading.level, 3, language.rawValue)
            let endingTwo = blocks[(second.id + 1)..<third.id]
            let endingThree = blocks[(third.id + 1)..<credits.id]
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
            guard case let .monologue(monologue)? = endingTwo.last?.content else {
                XCTFail("Expected ending 2 to end with a monologue immediately before ending 3: \(language.rawValue)")
                continue
            }
            for (paragraphs, count) in [(endingTwo.dropLast(), 3), (endingThree.dropLast(2), 4)] {
                XCTAssertEqual(paragraphs.count, count, language.rawValue)
                XCTAssertTrue(paragraphs.allSatisfy { block in
                    guard case let .paragraph(text) = block.content else { return false }
                    return !text.isEmpty && !block.revealOnHover
                }, language.rawValue)
            }
            guard case let .image(xiangzi, alt)? = endingThree.dropLast().last?.content,
                  xiangzi == Self.cyberpunkImage(21),
                  case let .poem(text, attribution)? = endingThree.last?.content else {
                XCTFail("Expected ending 3 to close with the Xiangzi image and poem: \(language.rawValue)")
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
                XCTAssertEqual(attribution, "—— 许立志 《我咽下一枚铁做的月亮》", language.rawValue)
            }
            XCTAssertFalse(alt.isEmpty, language.rawValue)
            XCTAssertTrue(third.heading.title.hasSuffix(alt), language.rawValue)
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

    @MainActor
    private func mountEndingTwoPlayer(in article: NSScrollView? = nil) throws
        -> (window: NSWindow, host: NSView, view: NSView, player: AVPlayer) {
        let guide = try XCTUnwrap(L10n.resource("Help/help.zh-CN.md"))
        let blocks = HelpMarkdownParser.parse(try String(contentsOf: guide, encoding: .utf8))
        let (blockID, monologue) = try XCTUnwrap(blocks.lazy.compactMap { block -> (Int, HelpMonologue)? in
            guard case let .monologue(value) = block.content, value.videoName == "Roy Batty.mp4" else { return nil }
            return (block.id, value)
        }.first, "Expected a Roy Batty monologue in ending 2")

        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 900),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let appeared = expectation(description: "HelpMonologueCard.onAppear")
        let host = NSHostingView(rootView: HelpMonologueCard(
            monologue: monologue, blockID: blockID, font: .systemFont(ofSize: 14),
            originalHighlights: .init(), attributionHighlights: .init()
        ).onAppear { appeared.fulfill() })
        host.sizingOptions = []
        if let article {
            window.contentView = article
            article.hasVerticalScroller = true
            host.frame = NSRect(x: 0, y: 0, width: article.contentSize.width, height: 1_800)
            article.documentView = host
            article.layoutSubtreeIfNeeded()
        } else {
            window.contentView = host
        }
        host.layoutSubtreeIfNeeded()
        wait(for: [appeared], timeout: 2)
        host.layoutSubtreeIfNeeded()

        // 不让测试直接链接 AVKit；播放器必须是项目自定义的 AVPlayerView 子类。
        let playerClass: AnyClass = try XCTUnwrap(NSClassFromString("AVPlayerView"))
        func playerView(in view: NSView) -> NSView? {
            if view.isKind(of: playerClass), String(describing: type(of: view)).contains("HelpMoviePlayerView") {
                return view
            }
            return view.subviews.lazy.compactMap { playerView(in: $0) }.first
        }
        let view = try XCTUnwrap(playerView(in: host), "Missing native AVPlayerView")
        let player = try XCTUnwrap(view.value(forKey: "player") as? AVPlayer)
        return (window, host, view, player)
    }

    @MainActor
    func testEndingTwoMountsPausedLocalAVPlayerView() throws {
        let (window, host, view, player) = try mountEndingTwoPlayer()
        defer { window.close() }
        let video = try XCTUnwrap(L10n.resource("Help/videos/Roy Batty.mp4"))
        let asset = try XCTUnwrap(player.currentItem?.asset as? AVURLAsset)
        XCTAssertTrue(asset.url.isFileURL)
        XCTAssertEqual(asset.url.standardizedFileURL, video.standardizedFileURL)
        XCTAssertEqual(player.timeControlStatus, .paused)
        XCTAssertEqual(player.rate, 0)

        // AVKit 将空的 speeds 通过 KVC 返回为 nil，确认原生倍速菜单已隐藏。
        let nativeSpeeds = view.value(forKey: "speeds") ?? []
        XCTAssertEqual((nativeSpeeds as? [Any])?.count, 0)

        let narrowSize = NSSize(width: 340, height: 900)
        window.setContentSize(narrowSize)
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(host.bounds.size, narrowSize)

        // 窄窗口下播放器仍保持在宿主视图范围内。
        let frame = view.convert(view.bounds, to: host)
        XCTAssertTrue(host.bounds.contains(frame), "Player \(frame) outside host \(host.bounds)")
    }

    @MainActor
    func testEndingTwoPlayerForwardsWheelWithoutEnclosingScrollView() throws {
        let (window, _, view, player) = try mountEndingTwoPlayer()
        defer { window.close() }
        XCTAssertNil(view.enclosingScrollView)
        let original = view.nextResponder
        let responder = HelpWheelResponder()
        view.nextResponder = responder
        defer { view.nextResponder = original }

        // 响应链中没有 NSScrollView，旧实现会直接丢弃这些事件。
        let pausedTime = player.currentTime()
        let events = try [helpWheel(.pixel, y: -32), helpWheel(.pixel, y: 0), helpWheel(.line, y: 2)]
        for (index, event) in events.enumerated() {
            view.scrollWheel(with: event)
            XCTAssertEqual(responder.events.count, index + 1)
            XCTAssertTrue(responder.events.last === event)
            XCTAssertEqual(player.timeControlStatus, .paused)
            XCTAssertEqual(player.rate, 0)
            XCTAssertEqual(CMTimeCompare(player.currentTime(), pausedTime), 0)
        }
    }

    @MainActor
    func testEndingTwoPlayerPassesWheelToArticle() throws {
        let article = HelpArticleScrollView()
        let (window, host, view, player) = try mountEndingTwoPlayer(in: article)
        defer { window.close() }
        XCTAssertTrue(view.enclosingScrollView === article)
        let parent = try XCTUnwrap(view.superview)
        let center = view.convert(view.bounds, to: host).midY
        host.scroll(NSPoint(x: 0, y: center - article.contentSize.height / 2))
        let pausedTime = player.currentTime()
        XCTAssertTrue(pausedTime.isNumeric)

        // 在画面中央和底部控制区取点，不依赖 AVKit 进度条的私有视图层级。
        let steps: [(CGScrollEventUnit, Int32)] = [(.pixel, -32), (.pixel, -16), (.line, -2),
                                                   (.pixel, 32), (.pixel, 16), (.line, 2), (.pixel, 0)]
        for nearControls in [false, true] {
            for (units, delta) in steps {
                let frame = view.convert(view.bounds, to: nil)
                let point = NSPoint(x: frame.midX, y: nearControls ? frame.minY + 12 : frame.midY)
                XCTAssertTrue(article.visibleRect.contains(article.convert(point, from: nil)))
                let screenPoint = window.convertPoint(toScreen: point)
                let event = try makeCurrent(helpWheel(units, y: delta, at: screenPoint))
                XCTAssertTrue(NSApp.currentEvent === event)
                XCTAssertEqual(event.hasPreciseScrollingDeltas, units == .pixel)
                XCTAssertEqual(event.scrollingDeltaY, CGFloat(delta))
                XCTAssertNil(view.hitTest(parent.convert(point, from: nil)))

                // 命中穿透与已锁定到播放器的连续滚轮是两条独立路径。
                let before = article.events.count
                view.scrollWheel(with: event)
                XCTAssertEqual(article.events.count, before + 1)
                XCTAssertTrue(article.events.last === event)
                XCTAssertEqual(player.timeControlStatus, .paused)
                XCTAssertEqual(player.rate, 0)
                XCTAssertEqual(CMTimeCompare(player.currentTime(), pausedTime), 0)
            }

            // 同一点在纯水平滚动时仍能命中，避免用播放器外的点误判穿透成功。
            let frame = view.convert(view.bounds, to: nil)
            let point = NSPoint(x: frame.midX, y: nearControls ? frame.minY + 12 : frame.midY)
            let horizontal = try makeCurrent(helpWheel(.pixel, y: 0, x: 16, at: window.convertPoint(toScreen: point)))
            XCTAssertNotEqual(horizontal.scrollingDeltaX, 0)
            XCTAssertNotNil(view.hitTest(parent.convert(point, from: nil)))
        }
    }

    func testPackagedStandardGuideKeepsOnlyRegularChaptersAndTheirMedia() throws {
        let macOS = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("macos")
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
            let expectedSectionCount = 11
            XCTAssertEqual(sections.map(\.level), Array(repeating: 3, count: expectedSectionCount), language.rawValue)
            guard sections.count == expectedSectionCount else { continue }
            XCTAssertTrue(sections[sections.count - 2].title.contains("3"), language.rawValue)
            func sectionBody(_ index: Int) -> ArraySlice<HelpBlock> {
                blocks[(sections[index].blockID + 1)..<sections[index + 1].blockID]
            }
            var modernTimes = sectionBody(6).makeIterator()
            guard case .paragraph? = modernTimes.next()?.content,
                  case .paragraph? = modernTimes.next()?.content,
                  case let .image(still, stillAlt)? = modernTimes.next()?.content,
                  still == Self.cyberpunkImage(18), !stillAlt.isEmpty,
                  case let .paragraph(introText)? = modernTimes.next()?.content, !introText.isEmpty,
                  case let .image(bladeRunner, _)? = modernTimes.next()?.content,
                  bladeRunner == Self.cyberpunkImage(19) else {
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
                    "现实中的大卫与露西", "大卫的一生", "功绩社会的赛博精神病",
                    "摩登时代与赛博朋克", "结局1：烈焰燃烧荒坂塔", "结局2：雨中泪水独白",
                    "结局3：我们都有光明的未来", "图像来源与致谢"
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
            let david = sectionBody(4)
            let cyberpsychosis = sectionBody(5)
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
                  case let .image(glitchImage, _)? = cyberpsychosis.dropFirst(2).first?.content,
                  glitchImage == Self.cyberpunkImage(17),
                  case let .chat(broadcast)? = cyberpsychosis.last?.content,
                  broadcast.map(\.role) == [.glitch] else {
                XCTFail("Expected keywords, glitch bubbles, the cyberninja image and a standalone glitch broadcast at the end of the section: \(language.rawValue)")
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
            let finale = sectionBody(7)
            guard finale.count == 4, case .paragraph = finale[finale.startIndex].content,
                  case .poem = finale[finale.startIndex + 1].content,
                  case .paragraph = finale[finale.startIndex + 2].content else {
                XCTFail("Expected the weavers’ poem between the two paragraphs of ending 1: \(language.rawValue)")
                continue
            }
            for (paragraphs, count) in [
                (outside.dropLast(), 3), (david.dropLast(), 3),
                (cyberpsychosis.dropFirst(3).dropLast(), 3)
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
            try assertImageGroup(outside, names: [Self.cyberpunkImage(7), Self.cyberpunkImage(8)], grid: false)
            try assertImageGroup(david, names: Self.davidLifeGrid, grid: true)
            if language == .system || language == .zhCN {
                guard case let .paragraph(legend)? = david.dropLast().last?.content else {
                    XCTFail("Expected the Afterlife paragraph immediately before David’s grid")
                    continue
                }
                XCTAssertEqual(legend, "在夜之城没有活着的传奇。所有传奇的终点，名字会化作来生酒单上一杯特调，供路过的人点单、啜饮。")
                XCTAssertTrue(david.last?.imageCaption?.contains("第二排中图") == true, language.rawValue)
            }
            guard case let .image(johnny, alt)? = finale.last?.content, johnny == Self.cyberpunkImage(20) else {
                XCTFail("Expected a standalone Johnny Silverhand image: \(language.rawValue)")
                continue
            }
            XCTAssertFalse(alt.isEmpty, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(alt, "强尼·银手")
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
            XCTAssertEqual(story.count, 2, language.rawValue)
            XCTAssertEqual(storyImages.map(\.name), [Self.cyberpunkImage(9), Self.cyberpunkImage(10)], language.rawValue)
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
            (Self.cyberpunkImage(17), ["2077", "CD Projekt Red"], ["2020", "CD Projekt Red"]),
            (Self.cyberpunkImage(18), ["1936"], ["1936"]),
            (Self.cyberpunkImage(19), ["2049", "2017"], ["2017"])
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
                XCTAssertEqual(alt.isEmpty, path == Self.cyberpunkImage(17), "\(language.rawValue): \(path)")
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

        let standardImages = [
            "1.jpg", "2.jpg", "3.jpg", "4.jpg", "5.jpg",
            "6.jpg", "7.gif", "8.jpg", "9.jpg", "10.jpg",
            "11.jpg", "12.jpg", "13.jpg", "14.jpg", "15.jpg",
            "bc-1.jpg", "bc-2.jpg", "bc-3.jpg", "yp-1.jpg", "yp-2.jpg", "yp-3.jpg"
        ].map { "images/\($0)" }
        let specialImages = (1...10).map { Self.cyberpunkImage($0) }
            + Self.davidLifeGrid
            + (17...21).map { Self.cyberpunkImage($0) }
        let expected = Set(standardImages + specialImages)

        for language in AppLanguage.allCases {
            let markdown = try loadGuide(language)
            let carouselStart = "<!-- flashback-carousel -->\n<img src=\"\(Self.cyberpunkImage(2))\" alt=\""
            XCTAssertTrue(markdown.contains(carouselStart), language.rawValue)
            let blocks = HelpMarkdownParser.parse(markdown)
            let names = blocks.flatMap { block -> [String] in
                switch block.content {
                case let .image(name, _): return [name]
                case let .carousel(slides), let .flashbackCarousel(slides), let .imageRow(slides), let .imageGrid(slides):
                    return slides.map(\.name)
                default: return []
                }
            }
            XCTAssertEqual(Set(names), expected, language.rawValue)
            XCTAssertEqual(names.filter { $0.hasPrefix("images/cyberpunk2027/") }, specialImages, language.rawValue)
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
            let url = try XCTUnwrap(HelpImageLayout.url(for: name), name)
            XCTAssertTrue(url.path.hasSuffix("/Help/\(name)"), name)
            XCTAssertNotNil(NSImage(contentsOf: url), name)
        }
    }
}
