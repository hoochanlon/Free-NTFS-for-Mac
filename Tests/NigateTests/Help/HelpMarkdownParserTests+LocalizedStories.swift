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

            let viewing = try XCTUnwrap(radio.radioFurtherViewing, language.rawValue)
            XCTAssertTrue(viewing.contains("{icon:youtube-1}"), language.rawValue)
            let related = NSMutableAttributedString(attributedString: HelpInlineText.parse(viewing))
            HelpInlineText.embedSymbols(in: related, font: .preferredFont(forTextStyle: .callout), color: .secondaryLabelColor)
            let youtube = "https://www.youtube.com/watch?v=AT5wV8r65mk"
            let title = language == .zhCN || language == .system ? "上岸上岸何处是岸" : "YouTube"
            for label in ["\u{FFFC}", title] {
                let match = try XCTUnwrap(related.string.range(of: label), language.rawValue)
                let position = NSRange(match, in: related.string).location
                let url = related.attribute(.link, at: position, effectiveRange: nil) as? URL
                XCTAssertEqual(url?.absoluteString, youtube, language.rawValue)
            }
            XCTAssertEqual(index.search(title).matches, [
                HelpSearchMatch(blockID: radio.id, part: .item(1), range: (related.string as NSString).range(of: title))
            ], language.rawValue)
            XCTAssertTrue(index.search(youtube).matches.isEmpty, language.rawValue)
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
            let poems = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true)).filter {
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
        try requireHelpSpecialPack()
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let original = "I've seen things you people wouldn't believe. Attack ships on fire off the shoulder of Orion. "
            + "I watched C-beams glitter in the dark near the Tannhäuser Gate. "
            + "All those moments will be lost in time, like tears in rain. Time to die."
        let videoName = "Roy Batty.mp4"
        let video = try XCTUnwrap(L10n.resource("Help/cyberpunk2027/videos/\(videoName)"))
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
            let afterImage = endingFourBody.dropFirst(5).dropLast()
            for (paragraphs, count) in [
                (endingTwoBody.dropLast(), 3), (endingThreeBody.dropLast(), 6), (endingFourBody.prefix(4), 4)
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
                  case let .poem(text, attribution)? = endingFourBody.last?.content else {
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
            XCTAssertEqual(illustration.footnoteGroups.count, 4, language.rawValue)
            let source = HelpInlineText.parse(try XCTUnwrap(illustration.footnoteGroups.last, language.rawValue))
            let icon = try XCTUnwrap(source.string.range(of: "{icon:bilibili}"), language.rawValue)
            let url = source.attribute(.link, at: NSRange(icon, in: source.string).location, effectiveRange: nil) as? URL
            XCTAssertEqual(url?.absoluteString, "https://www.bilibili.com/video/BV1STUfzpEX4", language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertTrue(figureCaption.contains("落到普通人身上\(HelpInlineText.footnoteIcon)，是明天还有没有活干。"))
                let index = HelpSearchIndex(blocks: [illustration])
                XCTAssertEqual(index.search("徐文荣").matches.map(\.part), [.footnote(1)])
                XCTAssertEqual(index.search("Gemini").matches.map(\.part), [.footnoteTitle])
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

    private func checkEndingFiveVideoLinks(_ note: String, language: AppLanguage) throws {
        let text = NSMutableAttributedString(attributedString: HelpInlineText.parse(note))
        HelpInlineText.embedSymbols(in: text, font: .preferredFont(forTextStyle: .body), color: .labelColor)
        XCTAssertEqual(text.string, HelpInlineText.searchableString(note) as String, language.rawValue)
        XCTAssertFalse(text.string.contains("1:13"), language.rawValue)
        var icons: [Int] = []
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            if value is NSTextAttachment { icons.append(range.location) }
        }
        let videos = ["https://www.youtube.com/watch?v=vt-DQsFtYeY", "https://www.youtube.com/watch?v=4QO1Io4IrOE"]
        XCTAssertEqual(icons.count, videos.count, language.rawValue)
        for (index, offset) in icons.enumerated() where index < videos.count {
            let attachment = try XCTUnwrap(text.attribute(.attachment, at: offset, effectiveRange: nil) as? NSTextAttachment)
            let image = try XCTUnwrap(attachment.image, language.rawValue)
            XCTAssertFalse(image.isTemplate, language.rawValue)
            let expectedAspect: CGFloat = index == 0 ? 256.0 / 180 : 400.0 / 300
            XCTAssertEqual(image.size.width / image.size.height, expectedAspect, accuracy: 0.05, language.rawValue)
            let link = text.attribute(.link, at: offset, effectiveRange: nil) as? URL
            XCTAssertEqual(link?.absoluteString, videos[index], language.rawValue)
        }
    }
}
