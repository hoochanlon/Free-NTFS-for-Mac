import AppKit
import SwiftUI
import XCTest
@testable import Nigate

extension HelpMarkdownParserTests {
    @MainActor
    func testLocalizedGuidesKeepHeadingCollapseAndGlitchSeparate() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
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
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
            let block = try XCTUnwrap(blocks.first { $0.paragraphEffect == .glitchKeywords }, language.rawValue)
            guard case let .paragraph(text) = block.content else { return XCTFail(language.rawValue) }
            let index = HelpSearchIndex(blocks: [block])
            XCTAssertTrue(index.search("glitch-keywords").matches.isEmpty)
            XCTAssertEqual(index.search(text).matches.map(\.part), [.body], language.rawValue)
            let base = HelpGlitchKeywords.colors(in: text, shift: 0)
            let rewind = HelpGlitchKeywords.colors(in: text, shift: -6)
            let forward = HelpGlitchKeywords.colors(in: text, shift: 8)
            XCTAssertEqual(base.count, 10, language.rawValue)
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
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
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
            let following = blocks.dropFirst(broadcast.id + 1)
            guard case let .chat(messages) = broadcast.content, messages.count == 1,
                  let message = messages.first, message.role == .glitch,
                  let title = following.first, case .paragraph = title.content, title.paragraphEffect == .shatter,
                  case .heading(3, _)? = following.dropFirst().first?.content else {
                XCTFail("Expected a standalone glitch broadcast, shattering text, then the Modern Times level-three heading: \(language.rawValue)")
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
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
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

            let list = try XCTUnwrap(radio.radioViewingList, language.rawValue)
            XCTAssertFalse(list.title.isEmpty, language.rawValue)
            XCTAssertFalse(list.title.contains("["), language.rawValue)
            let viewing = list.links
            XCTAssertTrue(viewing.hasPrefix("[{icon:youtube-1}"), language.rawValue)
            let related = NSMutableAttributedString(attributedString: HelpInlineText.parse(viewing))
            HelpInlineText.embedSymbols(in: related, font: .preferredFont(forTextStyle: .callout), color: .secondaryLabelColor)
            let titles = language == .zhTW ? [
                "上岸上岸何處是岸",
                "神秘男子中獎2.2億，巧合太多，引發全網熱議！",
                "又是普通男子中千萬大獎，中國彩票為何遭全網嘲諷？"
            ] : [
                "上岸上岸何处是岸",
                "神秘男子中奖2.2亿，巧合太多，引发全网热议！",
                "又是普通男子中千万大奖，中国彩票为何遭全网嘲讽？"
            ]
            let destinations = [
                "https://www.youtube.com/watch?v=AT5wV8r65mk",
                "https://www.bilibili.com/video/BV1ec411b7SD",
                "https://www.bilibili.com/video/BV1aT2UzREdX"
            ]
            let rows = viewing.components(separatedBy: "\n")
            XCTAssertEqual(rows.count, titles.count, language.rawValue)
            for (i, row) in rows.prefix(titles.count).enumerated() {
                let title = titles[i], destination = destinations[i]
                let icon = i == 0 ? "youtube-1" : "bilibili"
                let platform = i == 0 ? "YouTube" : "Bilibili"
                let label = "\(title) · \(platform) ↗"
                XCTAssertTrue(row.hasSuffix("[{icon:\(icon)} \(label)](\(destination))"), language.rawValue)
                let match = try XCTUnwrap(related.string.range(of: "\u{FFFC} \(label)"), language.rawValue)
                let linkRange = NSRange(match, in: related.string)
                for position in [linkRange.location, linkRange.location + 2, NSMaxRange(linkRange) - 1] {
                    let url = related.attribute(.link, at: position, effectiveRange: nil) as? URL
                    XCTAssertEqual(url?.absoluteString, destination, language.rawValue)
                }
                XCTAssertEqual(index.search(title).matches, [
                    HelpSearchMatch(blockID: radio.id, part: .item(2), range: (related.string as NSString).range(of: title))
                ], language.rawValue)
                XCTAssertTrue(index.search(destination).matches.isEmpty, language.rawValue)
            }
        }
    }

    func testLocalizedGuidesKeepHeineStanzasRefrainsAndNoteSearchable() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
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

        let original = ("我咽下一枚铁做的月亮", "许立志")
        for language in AppLanguage.allCases {
            let localized: (String, String) = switch language {
            case .system, .zhCN: original
            case .zhTW: ("我嚥下一枚鐵做的月亮", "許立志")
            case .ja: ("僕は鉄でできた月をひとつ呑み込んだ", "許立志")
            case .ko: ("나는 쇠로 만든 달 하나를 삼켰다", "쉬리즈")
            case .en: ("I Swallowed a Moon Made of Iron", "Xu Lizhi")
            case .de: ("Ich schluckte einen Mond aus Eisen", "Xu Lizhi")
            case .fr: ("J’ai avalé une lune de fer", "Xu Lizhi")
            case .esMX: ("Me tragué una luna de hierro", "Xu Lizhi")
            case .ptBR: ("Engoli uma lua de ferro", "Xu Lizhi")
            case .ru: ("Я проглотил железную луну", "Сюй Личжи")
            case .uk: ("Я проковтнув залізний місяць", "Сюй Лічжи")
            }
            let isChineseGuide = language == .system || language == .zhCN || language == .zhTW
            let expected = isChineseGuide ? [localized] : [original, localized]
            let poems = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true)).filter {
                if case .poem = $0.content { return true }
                return false
            }
            // 第一首是结局 1 的《西里西亚的纺织工人》。
            let versions = Array(poems.dropFirst())
            XCTAssertEqual(versions.count, expected.count, language.rawValue)
            let index = HelpSearchIndex(blocks: versions)
            for (moon, (title, author)) in zip(versions, expected) {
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
                let titleHits = index.search(title).matches
                XCTAssertEqual(titleHits.map(\.blockID), [moon.id, moon.id], language.rawValue)
                XCTAssertEqual(titleHits.map(\.part), [.body, .item(0)], language.rawValue)
                let authorHits = index.search(author).matches
                XCTAssertEqual(authorHits.map(\.blockID), [moon.id], language.rawValue)
                XCTAssertEqual(authorHits.map(\.part), [.item(0)], language.rawValue)
            }
            let dates = index.search("2013").matches
            XCTAssertEqual(dates.map(\.blockID), versions.map(\.id), language.rawValue)
            XCTAssertTrue(dates.allSatisfy { $0.part == .item(0) }, language.rawValue)
        }
    }

    func testLocalizedGuidesKeepRoyMonologueRainStillAndPoemInSeparateEndings() throws {
        try requireHelpSpecialPack()
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let original = "I've seen things you people wouldn't believe. Attack ships on fire off the shoulder of Orion. "
            + "I watched C-beams glitter in the dark near the Tannhäuser Gate. "
            + "All those moments will be lost in time, like tears in rain. Time to die."
        let videoName = "cyberpunk2027/videos/Tears in Rain.mp4"
        let video = try XCTUnwrap(L10n.resource("Help/\(videoName)"))
        XCTAssertTrue(video.isFileURL && FileManager.default.isReadableFile(atPath: video.path))

        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
            let sections = try XCTUnwrap(HelpMarkdownIndex.outline(in: blocks).last?.children, language.rawValue)
            let endings = sections.dropLast(2).suffix(5)
            let endingTwo = try XCTUnwrap(endings.dropLast(3).last, language.rawValue)
            let endingThree = try XCTUnwrap(endings.dropLast(2).last, language.rawValue)
            let endingFour = try XCTUnwrap(endings.dropLast().last, language.rawValue)
            let endingFive = try XCTUnwrap(endings.last, language.rawValue)
            let epilogue = try XCTUnwrap(sections.dropLast().last, language.rawValue)
            let credits = try XCTUnwrap(sections.last, language.rawValue)
            XCTAssertEqual(credits.heading.level, 3, language.rawValue)
            let endingTwoBody = blocks[(endingTwo.id + 1)..<endingThree.id]
            let endingThreeBody = blocks[(endingThree.id + 1)..<endingFour.id]
            let endingFourBody = blocks[(endingFour.id + 1)..<endingFive.id]
            let endingFiveBody = blocks[(endingFive.id + 1)..<epilogue.id]
            guard case let .paragraph(note)? = endingFiveBody.first?.content,
                  case let .list(signs)? = endingFiveBody.dropFirst(3).first?.content,
                  case let .paragraph(closingNote)? = endingFiveBody.dropLast().last?.content,
                  case let .image(figure, altText)? = endingFiveBody.last?.content else {
                XCTFail("Expected ending 5 to include the video note, warning signs, closing note and image: \(language.rawValue)")
                continue
            }
            try checkEndingFiveVideoLinks(note, language: language)
            XCTAssertEqual(signs.count, 7, language.rawValue)
            for (index, sign) in signs.enumerated() {
                guard case let .numbered(number) = sign.marker else {
                    XCTFail("Expected numbered signs in ending 5: \(language.rawValue)")
                    continue
                }
                XCTAssertEqual(number, index + 1, language.rawValue)
                XCTAssertTrue(sign.text.hasPrefix("**"), language.rawValue)
            }
            XCTAssertEqual(figure, Self.kremlinFlags, language.rawValue)
            XCTAssertFalse(altText.isEmpty, language.rawValue)
            XCTAssertTrue(closingNote.contains("2022"), language.rawValue)
            let creditParagraphs = blocks.dropFirst(credits.id + 1).compactMap { block -> String? in
                guard case let .paragraph(text) = block.content else { return nil }
                return text
            }
            for term in ["CD PROJEKT RED", "CDPR", "TRIGGER", "2077", "2027", "MIT"] {
                XCTAssertTrue(creditParagraphs.contains { $0.contains(term) }, "\(language.rawValue): missing \(term) in credits")
            }
            let contact = HelpInlineText.parse(try XCTUnwrap(creditParagraphs.last, language.rawValue))
            var links: [String] = []
            contact.enumerateAttribute(.link, in: NSRange(location: 0, length: contact.length)) { value, _, _ in
                if let url = value as? URL { links.append(url.absoluteString) }
            }
            XCTAssertTrue(links.contains("mailto:hoochanlon@outlook.com"), language.rawValue)
            let scene = Array(endingTwoBody)
            guard scene.count == 5,
                  case .paragraph = scene[0].content,
                  case let .monologue(monologue) = scene[1].content,
                  case .paragraph = scene[2].content,
                  case let .video(name) = scene[3].content,
                  case let .paragraph(closing) = scene[4].content else {
                XCTFail("Expected prose, monologue, prose, video and closing line in ending 2: \(language.rawValue)")
                continue
            }
            XCTAssertNil(scene[1].imageCaption, language.rawValue)
            XCTAssertEqual(name, videoName, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertTrue(closing.hasPrefix("泪水与雨水交融"), language.rawValue)
            }
            let videoBlock = scene[3]
            let videoCaption = try XCTUnwrap(videoBlock.imageCaption, language.rawValue)
            let videoLines = videoCaption.split(separator: "\n")
            XCTAssertEqual(videoLines.count, 2, language.rawValue)
            XCTAssertTrue(videoLines.last?.contains("1982") == true, language.rawValue)
            let videoIndex = HelpSearchIndex(blocks: [videoBlock])
            XCTAssertEqual(videoIndex.search("1982").matches.map(\.part), [.item(0)], language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertTrue(videoCaption.contains("雷德利·斯科特执导的电影《银翼杀手》"), language.rawValue)
            }
            guard case let .image(still, _)? = endingThreeBody.last?.content,
                  still == Self.bladeRunnerRain else {
                XCTFail("Expected ending 3 to close with the Blade Runner 2049 still: \(language.rawValue)")
                continue
            }
            let caption = try XCTUnwrap(endingThreeBody.last?.imageCaption, language.rawValue)
            let lines = caption.split(separator: "\n")
            XCTAssertEqual(lines.count, 2, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(lines.first, "一场雨的错觉，抵不过无法交换的感知边界。", language.rawValue)
            }
            let isChineseGuide = language == .system || language == .zhCN || language == .zhTW
            let poems = endingFourBody.suffix(isChineseGuide ? 1 : 2)
            let afterImage = endingFourBody.dropFirst(5).dropLast(poems.count)
            for (paragraphs, count) in [
                (endingThreeBody.dropLast(), 6), (endingFourBody.prefix(4), 4)
            ] {
                XCTAssertEqual(paragraphs.count, count, language.rawValue)
                XCTAssertTrue(paragraphs.allSatisfy { block in
                    guard case let .paragraph(text) = block.content else { return false }
                    return !text.isEmpty && block.paragraphEffect == nil
                }, language.rawValue)
            }
            guard let illustration = endingFourBody.dropFirst(4).first,
                  case let .image(xiangzi, alt) = illustration.content,
                  xiangzi == Self.figure("endings/bright-future.jpg"),
                  afterImage.count == 2, let clipping = afterImage.first,
                  case let .newsprint(paragraphs) = clipping.content,
                  let transition = afterImage.last, transition.paragraphEffect == .poemIntro,
                  case let .paragraph(line) = transition.content,
                  case let .poem(text, attribution)? = poems.first?.content,
                  case .poem? = poems.last?.content else {
                XCTFail("Expected the illustration, commentary and centered lead-in before the poem in ending 4: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(paragraphs.count, 2, language.rawValue)
            let clippingIndex = HelpSearchIndex(blocks: [clipping])
            for (index, paragraph) in paragraphs.enumerated() {
                XCTAssertEqual(clippingIndex.search(paragraph).matches.map(\.part), [.item(index)], language.rawValue)
            }
            XCTAssertEqual(line.split(separator: "\n").count, 2, language.rawValue)
            XCTAssertEqual(HelpInlineText.parse(line).string, line, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(line, "从挂在脖子上的电子镣铐，\n到咽进身体里的工业螺丝。", language.rawValue)
            }
            if language != .zhTW {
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
            let figureCaption = try XCTUnwrap(illustration.imageCaption, language.rawValue)
            let captionLines = figureCaption.components(separatedBy: "\n")
            XCTAssertEqual(captionLines.count, 3, language.rawValue)
            XCTAssertTrue(captionLines.first?.contains(HelpInlineText.footnoteIcon) == true, language.rawValue)
            XCTAssertTrue(captionLines.dropFirst().first?.contains("Gemini") == true, language.rawValue)
            let viewing = HelpInlineText.parse(try XCTUnwrap(captionLines.last, language.rawValue))
            XCTAssertTrue(viewing.string.hasPrefix("{sf:film} "), language.rawValue)
            XCTAssertNil(viewing.attribute(.link, at: 0, effectiveRange: nil), language.rawValue)
            let viewingIcon = try XCTUnwrap(viewing.string.range(of: "{icon:bilibili}"), language.rawValue)
            let viewingURL = viewing.attribute(.link, at: NSRange(viewingIcon, in: viewing.string).location, effectiveRange: nil) as? URL
            XCTAssertEqual(viewingURL?.absoluteString, "https://www.bilibili.com/video/BV1Rd2FzoEik", language.rawValue)
            let viewingTitle = language == .zhTW
                ? "【125期】日本養老文字遊戲，訓練慘劇瞞報，二手消費走熱，員工識別證全程監控"
                : "【125期】日本养老文字游戏，训练惨剧瞒报，二手消费走热，工牌全程监控"
            XCTAssertTrue(viewing.string.hasSuffix("{icon:bilibili} \(viewingTitle) · Bilibili ↗"), language.rawValue)
            let index = HelpSearchIndex(blocks: [illustration])
            XCTAssertEqual(index.search(viewingTitle).matches.map(\.part), [.footnoteTitle], language.rawValue)
            XCTAssertEqual(illustration.footnoteGroups.count, 4, language.rawValue)
            let source = HelpInlineText.parse(try XCTUnwrap(illustration.footnoteGroups.last, language.rawValue))
            let icon = try XCTUnwrap(source.string.range(of: "{icon:bilibili}"), language.rawValue)
            let url = source.attribute(.link, at: NSRange(icon, in: source.string).location, effectiveRange: nil) as? URL
            XCTAssertEqual(url?.absoluteString, "https://www.bilibili.com/video/BV1STUfzpEX4", language.rawValue)
            let sourceTitle = language == .zhTW
                ? "橫店三十年：十萬路人甲、半個影視圈，與一座小鎮的浮沉【浪潮】"
                : "横店三十年：十万路人甲、半个影视圈，与一座小镇的浮沉【浪潮】"
            XCTAssertTrue(source.string.contains(sourceTitle), language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertTrue(figureCaption.contains("落到普通人身上\(HelpInlineText.footnoteIcon)，是明天还有没有活干。"))
                XCTAssertEqual(index.search("徐文荣").matches.map(\.part), [.footnote(1)])
                XCTAssertEqual(index.search("Gemini").matches.map(\.part), [.footnoteTitle])
            }
            XCTAssertFalse(alt.isEmpty, language.rawValue)
            XCTAssertTrue(endingFour.heading.title.hasSuffix(alt), language.rawValue)
            XCTAssertEqual(monologue.original, original, language.rawValue)
            XCTAssertEqual(monologue.attribution, "—— Roy Batty", language.rawValue)
            for paragraph in [scene[0], scene[2], scene[4]] {
                XCTAssertNil(paragraph.paragraphEffect, language.rawValue)
            }
            if language == .en {
                XCTAssertNil(monologue.translation, language.rawValue)
            } else {
                let translation = try XCTUnwrap(monologue.translation, language.rawValue)
                XCTAssertFalse(translation.label.isEmpty, language.rawValue)
                XCTAssertFalse(translation.text.isEmpty, language.rawValue)
            }
        }
    }

    private func checkEndingFiveVideoLinks(_ note: String, language: AppLanguage) throws {
        let text = NSMutableAttributedString(attributedString: HelpInlineText.parse(note))
        HelpInlineText.embedSymbols(in: text, font: .preferredFont(forTextStyle: .body), color: .labelColor)
        XCTAssertEqual(text.string, HelpInlineText.searchableString(note) as String, language.rawValue)
        XCTAssertFalse(text.string.contains("1:13"), language.rawValue)
        var icons: [Int] = []
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            if value is NSTextAttachment { icons.append(range.location) }
        }
        // BBC 中文原题为繁体，仅简体版和默认回退版转换为简体。
        let sovietTitle = language == .zhTW ? "《蘇聯解體前的七大信號》" : "《苏联解体前的七大信号》"
        let bbcTitle = language == .zhCN || language == .system
            ? "《“上岸”：千万中国毕业生求职记 揭开国企招聘骗局》"
            : "《「上岸」：千萬中國畢業生求職記 揭開國企招聘騙局》"
        let videos = [
            (title: sovietTitle, url: "https://www.youtube.com/watch?v=vt-DQsFtYeY"),
            (title: bbcTitle, url: "https://www.youtube.com/watch?v=4QO1Io4IrOE")
        ]
        XCTAssertEqual(icons.count, videos.count, language.rawValue)
        for (index, offset) in icons.enumerated() where index < videos.count {
            let attachment = try XCTUnwrap(text.attribute(.attachment, at: offset, effectiveRange: nil) as? NSTextAttachment)
            let image = try XCTUnwrap(attachment.image, language.rawValue)
            XCTAssertFalse(image.isTemplate, language.rawValue)
            let expectedAspect: CGFloat = index == 0 ? 256.0 / 180 : 400.0 / 300
            XCTAssertEqual(image.size.width / image.size.height, expectedAspect, accuracy: 0.05, language.rawValue)
            let video = videos[index]
            let titleRange = try XCTUnwrap(text.string.range(of: video.title), language.rawValue)
            for position in [offset, NSRange(titleRange, in: text.string).location] {
                let link = text.attribute(.link, at: position, effectiveRange: nil) as? URL
                XCTAssertEqual(link?.absoluteString, video.url, language.rawValue)
            }
        }
    }
}
