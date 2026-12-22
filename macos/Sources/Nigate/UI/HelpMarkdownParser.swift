import Foundation
import AppKit

struct HelpBlock: Identifiable {
    enum Content {
        case heading(level: Int, text: String)
        case paragraph(String)
        case list([HelpListItem])
        case code(language: String, source: String)
        case callout(kind: HelpCalloutKind, text: String)
        case monologue(HelpMonologue)
        case poem(text: String, attribution: String)
        case chat([HelpChatMessage])
        case table([[String]])
        case image(name: String, alt: String)
        case carousel([HelpSlide])
        case flashbackCarousel([HelpSlide])
        case imageRow([HelpSlide])
        case imageGrid([HelpSlide])
    }

    let id: Int
    let content: Content
    var outlineTitle: String? = nil
    var headingEffect: HelpHeadingEffect? = nil
    var imageCaption: String? = nil
    var radioCredit: String? = nil
    var poemNote: String? = nil
    enum ParagraphEffect: String {
        case revealOnHover = "<!-- reveal-on-hover -->"
        case glitchKeywords = "<!-- glitch-keywords -->"
    }

    var paragraphEffect: ParagraphEffect? = nil
    var revealOnHover: Bool { paragraphEffect == .revealOnHover }

    // 长诗按节设置滚动锚点，短诗沿用原来的正文定位。
    static func poemStanzas(_ text: String) -> [(part: HelpTextPart, text: String)] {
        let stanzas = text.components(separatedBy: "\n\n")
        guard stanzas.count > 1 else { return [(.body, text)] }
        // 分节诗逐行居中。渲染与搜索共用去掉行首尾空白的文本，原诗保留缩进。
        return stanzas.enumerated().map { index, stanza in
            let lines = stanza.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            return (.stanza(index), lines.joined(separator: "\n"))
        }
    }
}

/// 各译文按语义标记动效词，撕裂词和故障词的顺序可以互换，连接词可单独指定心跳。
struct HelpHeadingEffect: Equatable {
    let glitch: NSRange
    let collapse: NSRange?
    let heartbeat: NSRange?

    init?(title: String, targets: String) {
        let text = HelpInlineText.searchableString(title)
        let parts = targets.components(separatedBy: ";").map { $0.trimmingCharacters(in: .whitespaces) }
        func value(after label: String) -> String? {
            guard let part = parts.dropFirst().first(where: { $0.hasPrefix(label) }) else { return nil }
            return part.dropFirst(label.count).trimmingCharacters(in: .whitespaces)
        }
        func range(of word: String, within bounds: NSRange? = nil) -> NSRange? {
            guard !word.isEmpty else { return nil }
            let range = text.range(of: word, options: [], range: bounds ?? NSRange(location: 0, length: text.length))
            return range.location == NSNotFound ? nil : range
        }
        guard let glitch = range(of: parts[0]) else { return nil }
        self.glitch = glitch

        let other = value(after: "collapse:").flatMap { range(of: $0) }
        collapse = other.flatMap { NSIntersectionRange(glitch, $0).length == 0 ? $0 : nil }

        // 短介词也可能出现在关键词内部；只在两词之间查找，不假定译文词序。
        let connector = value(after: "heartbeat:")
        if let collapse {
            let (first, last) = glitch.location < collapse.location ? (glitch, collapse) : (collapse, glitch)
            let gap = NSRange(location: NSMaxRange(first), length: last.location - NSMaxRange(first))
            heartbeat = connector.flatMap { range(of: $0, within: gap) }
        } else {
            let candidate = connector.flatMap { range(of: $0) }
            heartbeat = candidate.flatMap { NSIntersectionRange(glitch, $0).length == 0 ? $0 : nil }
        }
    }
}

struct HelpMonologue {
    struct Translation {
        let label: String
        let text: String
    }

    let original: String
    let attribution: String
    let videoName: String
    let translation: Translation?
}

struct HelpChatMessage: Identifiable {
    enum Role: String {
        case left = "[!CHAT-LEFT]"
        case right = "[!CHAT-RIGHT]"
        case system = "[!CHAT-SYSTEM]"
        case glitch = "[!CHAT-GLITCH]"
        case glitchLeft = "[!CHAT-GLITCH-LEFT]"
        case glitchRight = "[!CHAT-GLITCH-RIGHT]"
    }

    let id: Int
    let role: Role
    let text: String

    var isGlitchBubble: Bool {
        role == .glitchLeft || role == .glitchRight
    }

    func glitchLine(at beat: Int, highlights: HelpTextHighlights) -> (text: String, highlights: HelpTextHighlights) {
        guard isGlitchBubble, text.contains("\n") else { return (text, highlights) }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let playing = lines[beat % lines.count]
        guard let match = highlights.current ?? highlights.ranges.first else {
            return (String(playing), highlights)
        }

        // 搜索索引使用整条消息的 UTF-16 坐标，TextKit 只绘制命中的那一句。
        for line in lines {
            let bounds = NSRange(line.startIndex..<line.endIndex, in: text)
            guard NSLocationInRange(match.location, bounds) else { continue }
            func localRange(_ range: NSRange) -> NSRange? {
                let hit = NSIntersectionRange(range, bounds)
                guard hit.length > 0 else { return nil }
                return NSRange(location: hit.location - bounds.location, length: hit.length)
            }
            return (String(line), HelpTextHighlights(
                ranges: highlights.ranges.compactMap(localRange), current: highlights.current.flatMap(localRange)
            ))
        }
        return (String(playing), HelpTextHighlights())
    }
}

struct HelpListItem: Identifiable {
    enum Marker {
        case bullet
        case numbered(Int)
    }

    let id: Int
    let depth: Int
    let marker: Marker
    var text: String
}

enum HelpCalloutKind: String {
    case note = "NOTE"
    case radio = "RADIO"
    case tip = "TIP"
    case important = "IMPORTANT"
    case warning = "WARNING"
    case caution = "CAUTION"

    init(marker: String) {
        let normalized = marker.uppercased()
        self = normalized == "WARN" ? .warning : (Self(rawValue: normalized) ?? .note)
    }
}

typealias HelpSlide = (name: String, alt: String)

enum HelpMarkdownParser {
    private enum ImageGroupMarker: String {
        case carousel = "<!-- carousel -->"
        case flashbackCarousel = "<!-- flashback-carousel -->"
        case imageRow = "<!-- image-row -->"
        case imageGrid = "<!-- image-grid -->"
    }

    private struct ParsedListItem {
        let indentation: Int
        let marker: HelpListItem.Marker
        let text: String
    }

    static func parse(_ markdown: String) -> [HelpBlock] {
        let lines = markdown.components(separatedBy: .newlines)
        var blocks: [HelpBlock] = []
        var index = 0

        func append(_ content: HelpBlock.Content) {
            blocks.append(HelpBlock(id: blocks.count, content: content))
        }

        // 只读取紧邻图片、视频、广播卡片或诗歌的说明，不跨空行。
        func takeCaption() -> String? {
            guard index < lines.count, let caption = parseCaption(in: lines[index]) else { return nil }
            index += 1
            return caption.replacingOccurrences(of: "<br>", with: "\n")
        }

        func appendImage(_ image: HelpSlide) {
            blocks.append(HelpBlock(id: blocks.count, content: .image(name: image.name, alt: image.alt),
                                    imageCaption: takeCaption()))
        }

        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty || HelpBlock.ParagraphEffect(rawValue: trimmed) != nil {
                index += 1
            } else if trimmed.hasPrefix("```") {
                let language = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                index += 1
                var code: [String] = []
                while index < lines.count && !lines[index].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    code.append(lines[index])
                    index += 1
                }
                if index < lines.count { index += 1 }
                append(.code(language: language, source: code.joined(separator: "\n")))
            } else if let heading = heading(in: trimmed) {
                // 可选的行尾注释只供目录使用，不进入标题正文和查找索引。
                var title = heading.text
                var outlineTitle: String?
                let parts = heading.text.components(separatedBy: "<!-- toc:")
                if parts.count == 2, parts[1].hasSuffix("-->"), !parts[0].isEmpty {
                    title = parts[0].trimmingCharacters(in: .whitespaces)
                    let short = parts[1].dropLast(3).trimmingCharacters(in: .whitespaces)
                    outlineTitle = short.isEmpty ? nil : short
                }
                index += 1
                // 紧跟标题的注释只指定动效词，使用与查找、TextKit 一致的可见文字坐标。
                var effect: HelpHeadingEffect?
                if index < lines.count {
                    let marker = lines[index].trimmingCharacters(in: .whitespaces)
                    let prefix = "<!-- glitch-heading:"
                    if marker.hasPrefix(prefix), marker.hasSuffix("-->") {
                        index += 1
                        let targets = marker.dropFirst(prefix.count).dropLast(3)
                        effect = HelpHeadingEffect(title: title, targets: String(targets))
                    }
                }
                blocks.append(HelpBlock(id: blocks.count, content: .heading(level: heading.level, text: title),
                                        outlineTitle: outlineTitle, headingEffect: effect))
            } else if isTableHeader(at: index, lines: lines) {
                let rows = parseTable(at: &index, lines: lines)
                append(.table(rows))
            } else if trimmed.hasPrefix(">") {
                let content = parseCallout(at: &index, lines: lines)
                if case .callout(.radio, _) = content, let credit = takeCaption() {
                    blocks.append(HelpBlock(id: blocks.count, content: content, radioCredit: credit))
                } else if case .monologue = content {
                    blocks.append(HelpBlock(id: blocks.count, content: content, imageCaption: takeCaption()))
                } else if case .poem = content {
                    blocks.append(HelpBlock(id: blocks.count, content: content, poemNote: takeCaption()))
                } else {
                    append(content)
                }
            } else if let marker = ImageGroupMarker(rawValue: trimmed) {
                // 只分组标记后紧邻的图片，空行结束分组，单图仍作独立插图。
                index += 1
                var slides: [HelpSlide] = []
                while index < lines.count,
                      let image = parseImage(in: lines[index].trimmingCharacters(in: .whitespaces)) {
                    slides.append(image)
                    index += 1
                }
                if slides.count > 1 {
                    switch marker {
                    case .carousel:
                        append(.carousel(slides))
                    case .flashbackCarousel:
                        blocks.append(HelpBlock(id: blocks.count, content: .flashbackCarousel(slides), imageCaption: takeCaption()))
                    case .imageRow:
                        append(.imageRow(slides))
                    case .imageGrid:
                        blocks.append(HelpBlock(id: blocks.count, content: .imageGrid(slides), imageCaption: takeCaption()))
                    }
                } else if let image = slides.first {
                    appendImage(image)
                }
            } else if let image = parseImage(in: trimmed) {
                index += 1
                appendImage(image)
            } else if parseListItem(line) != nil {
                let items = parseList(at: &index, lines: lines)
                append(.list(items))
            } else {
                // 只看段首的上一行，标记不跨空行或其他块生效。
                let marker = index > 0 ? lines[index - 1].trimmingCharacters(in: .whitespaces) : ""
                let paragraph = parseParagraph(at: &index, lines: lines)
                if !paragraph.isEmpty {
                    blocks.append(HelpBlock(id: blocks.count, content: .paragraph(paragraph),
                                            paragraphEffect: HelpBlock.ParagraphEffect(rawValue: marker)))
                }
            }
        }

        return blocks
    }

    private static func heading(in line: String) -> (level: Int, text: String)? {
        let level = line.prefix(while: { $0 == "#" }).count
        guard (1...6).contains(level) else { return nil }
        let remainder = line.dropFirst(level)
        guard remainder.first?.isWhitespace == true else { return nil }
        let text = remainder.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        return (level, text)
    }

    private static func parseParagraph(at index: inout Int, lines: [String]) -> String {
        var parts: [String] = []
        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !startsBlock(at: index, lines: lines) else { break }
            parts.append(trimmed)
            index += 1
        }
        if parts.isEmpty {
            index += 1
            return ""
        }
        return parts.joined(separator: " ")
    }

    private static func startsBlock(at index: Int, lines: [String]) -> Bool {
        let trimmed = lines[index].trimmingCharacters(in: .whitespaces)
        return trimmed.hasPrefix("```")
            || heading(in: trimmed) != nil
            || trimmed.hasPrefix(">")
            || HelpBlock.ParagraphEffect(rawValue: trimmed) != nil
            || ImageGroupMarker(rawValue: trimmed) != nil
            || parseImage(in: trimmed) != nil
            || parseListItem(lines[index]) != nil
            || isTableHeader(at: index, lines: lines)
    }

    private static func parseImage(in line: String) -> (name: String, alt: String)? {
        if let markdown = parseMarkdownImage(in: line) { return markdown }
        return parseHTMLImage(in: line)
    }

    private static func parseCaption(in line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let start = "<figcaption>", end = "</figcaption>"
        guard trimmed.hasPrefix(start), trimmed.hasSuffix(end) else { return nil }
        let caption = trimmed.dropFirst(start.count).dropLast(end.count).trimmingCharacters(in: .whitespaces)
        guard !caption.isEmpty, !caption.contains(start), !caption.contains(end) else { return nil }
        return caption
    }

    private static func parseMarkdownImage(in line: String) -> (name: String, alt: String)? {
        guard line.hasPrefix("!["),
              let altEnd = line.firstIndex(of: "]"),
              line[line.index(after: altEnd)...].hasPrefix("("),
              line.hasSuffix(")") else { return nil }

        let alt = String(line[line.index(line.startIndex, offsetBy: 2)..<altEnd])
        let pathStart = line.index(altEnd, offsetBy: 2)
        let pathEnd = line.index(before: line.endIndex)
        guard pathStart < pathEnd else { return nil }

        var name = String(line[pathStart..<pathEnd]).trimmingCharacters(in: .whitespaces)
        if let space = name.firstIndex(where: { $0.isWhitespace }) {
            name = String(name[..<space])
        }
        name = normalizeImageName(name)
        guard !name.isEmpty else { return nil }
        return (name, alt)
    }

    private static func parseHTMLImage(in line: String) -> (name: String, alt: String)? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.lowercased().hasPrefix("<img") else { return nil }
        guard let src = htmlAttribute("src", in: trimmed) else { return nil }
        let name = normalizeImageName(src)
        guard !name.isEmpty else { return nil }
        return (name, htmlAttribute("alt", in: trimmed) ?? "")
    }

    private static func normalizeImageName(_ raw: String) -> String {
        var name = raw.trimmingCharacters(in: .whitespaces)
        name = name.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        if name.hasPrefix("./") {
            name.removeFirst(2)
        }
        return name
    }

    private static func htmlAttribute(_ name: String, in tag: String) -> String? {
        guard let regex = try? NSRegularExpression(
            pattern: "\(name)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s>]+))",
            options: .caseInsensitive
        ) else { return nil }
        let range = NSRange(tag.startIndex..., in: tag)
        guard let match = regex.firstMatch(in: tag, range: range) else { return nil }
        for index in 1...3 {
            let captured = match.range(at: index)
            if captured.location != NSNotFound, let swiftRange = Range(captured, in: tag) {
                return String(tag[swiftRange])
            }
        }
        return nil
    }

    private static func parseListItem(_ line: String) -> ParsedListItem? {
        let indentation = line.prefix(while: { $0 == " " || $0 == "\t" })
            .reduce(into: 0) { count, character in count += character == "\t" ? 2 : 1 }
        let content = line.dropFirst(line.prefix(while: { $0 == " " || $0 == "\t" }).count)
        guard let first = content.first else { return nil }

        if "-*+".contains(first), content.dropFirst().first?.isWhitespace == true {
            let text = content.dropFirst().drop(while: { $0.isWhitespace })
            return ParsedListItem(indentation: indentation, marker: .bullet, text: String(text))
        }

        let digits = content.prefix(while: \.isNumber)
        guard !digits.isEmpty, let number = Int(digits) else { return nil }
        let suffix = content.dropFirst(digits.count)
        guard let punctuation = suffix.first, punctuation == "." || punctuation == ")",
              suffix.dropFirst().first?.isWhitespace == true else { return nil }
        let text = suffix.dropFirst().drop(while: { $0.isWhitespace })
        return ParsedListItem(indentation: indentation, marker: .numbered(number), text: String(text))
    }

    private static func parseList(at index: inout Int, lines: [String]) -> [HelpListItem] {
        var items: [HelpListItem] = []
        var lastIndentation = 0

        while index < lines.count {
            let line = lines[index]
            if let parsed = parseListItem(line) {
                let item = HelpListItem(
                    id: items.count,
                    depth: parsed.indentation / 2,
                    marker: parsed.marker,
                    text: parsed.text
                )
                items.append(item)
                lastIndentation = parsed.indentation
                index += 1
            } else {
                let indentation = line.prefix(while: { $0 == " " || $0 == "\t" })
                    .reduce(into: 0) { count, character in count += character == "\t" ? 2 : 1 }
                let continuation = line.trimmingCharacters(in: .whitespaces)
                guard !continuation.isEmpty, HelpBlock.ParagraphEffect(rawValue: continuation) == nil,
                      indentation > lastIndentation, !items.isEmpty else { break }
                items[items.count - 1].text += " " + continuation
                index += 1
            }
        }

        return items
    }

    private static func parseChat(_ lines: [String]) -> [HelpChatMessage]? {
        var messages: [HelpChatMessage] = []
        for (id, line) in lines.enumerated() {
            guard let separator = line.firstIndex(where: \.isWhitespace),
                  let role = HelpChatMessage.Role(rawValue: line[..<separator].uppercased()) else { return nil }
            var text = line[separator...].trimmingCharacters(in: .whitespaces)
            if role == .glitchLeft || role == .glitchRight {
                // 同一气泡的每个换行是一拍，保留换行以便按原文搜索。
                text = text.components(separatedBy: "<br>")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }.joined(separator: "\n")
            }
            guard !text.isEmpty else { return nil }
            messages.append(HelpChatMessage(id: id, role: role, text: text))
        }
        return messages
    }

    private static func parseMonologue(_ lines: [String]) -> HelpMonologue? {
        func value(_ line: String, after marker: String) -> String? {
            guard let separator = line.firstIndex(where: \.isWhitespace),
                  line[..<separator].uppercased() == marker else { return nil }
            let text = line[separator...].trimmingCharacters(in: .whitespaces)
            return text.isEmpty ? nil : text
        }

        guard lines.count == 4 || lines.count == 6,
              let videoName = value(lines[0], after: "[!MONOLOGUE]"),
              videoName.range(of: #"^[\w-]+(?: +[\w-]+)*\.mp4$"#, options: [.regularExpression, .caseInsensitive]) != nil,
              !lines[1].isEmpty, !lines[1].hasPrefix("[!"), lines[2].isEmpty,
              value(lines[3], after: "——") != nil else { return nil }

        var translation: HelpMonologue.Translation?
        if lines.count == 6 {
            guard let label = value(lines[4], after: "[!TRANSLATION]"),
                  !lines[5].isEmpty, !lines[5].hasPrefix("[!") else { return nil }
            translation = .init(label: label, text: lines[5])
        }
        return HelpMonologue(original: lines[1], attribution: lines[3], videoName: videoName, translation: translation)
    }

    private static func parseCallout(at index: inout Int, lines: [String]) -> HelpBlock.Content {
        var quoteLines: [String] = []
        while index < lines.count {
            let trimmed = lines[index].trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(">") else { break }
            let line = trimmed.dropFirst()
            if quoteLines.first?.uppercased() == "[!POEM]" {
                // 只去掉引用标记后的一个分隔空格，诗行的缩进属于正文。
                quoteLines.append(String(line.dropFirst(line.first == " " ? 1 : 0)))
            } else {
                quoteLines.append(line.trimmingCharacters(in: .whitespaces))
            }
            index += 1
        }

        // 独白、诗歌和对话都要整组有效，否则保留原引用内容。
        if let monologue = parseMonologue(quoteLines) {
            return .monologue(monologue)
        }
        if quoteLines.first?.uppercased() == "[!POEM]", let separator = quoteLines.lastIndex(of: "") {
            // 最后一个空行分隔诗句和落款；创作日期可另起一行，仍与署名一起检索。
            let verses = quoteLines[1..<separator]
            let credit = quoteLines[(separator + 1)...]
            if verses.first?.isEmpty == false, verses.last?.isEmpty == false,
               credit.count <= 2, credit.first?.hasPrefix("—— ") == true {
                return .poem(text: verses.joined(separator: "\n"), attribution: credit.joined(separator: "\n"))
            }
        }
        if let messages = parseChat(quoteLines) {
            return .chat(messages)
        }

        var kind = HelpCalloutKind.note
        if let marker = quoteLines.first,
           marker.range(
            of: #"^\[!(NOTE|RADIO|TIP|IMPORTANT|WARNING|WARN|CAUTION)\]$"#,
            options: [.regularExpression, .caseInsensitive]
           ) != nil {
            kind = HelpCalloutKind(marker: String(marker.dropFirst(2).dropLast()))
            quoteLines.removeFirst()
        }
        return .callout(kind: kind, text: quoteLines.joined(separator: "\n"))
    }

    private static func isTableHeader(at index: Int, lines: [String]) -> Bool {
        guard index + 1 < lines.count,
              lines[index].contains("|"),
              lines[index + 1].contains("|") else { return false }
        let separatorCells = tableCells(in: lines[index + 1])
        return !separatorCells.isEmpty && separatorCells.allSatisfy {
            $0.range(of: #"^:?-{3,}:?$"#, options: .regularExpression) != nil
        }
    }

    private static func parseTable(at index: inout Int, lines: [String]) -> [[String]] {
        var rows = [tableCells(in: lines[index])]
        index += 2
        while index < lines.count {
            let line = lines[index].trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, line.contains("|") else { break }
            rows.append(tableCells(in: line))
            index += 1
        }
        return rows
    }

    private static func tableCells(in line: String) -> [String] {
        line.trimmingCharacters(in: .whitespaces)
            .trimmingCharacters(in: CharacterSet(charactersIn: "|"))
            .components(separatedBy: "|")
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }
}

struct HelpHeading: Identifiable {
    let blockID: Int
    let level: Int
    let title: String
    var outlineTitle: String? = nil

    var id: Int { blockID }
}

struct HelpOutlineNode: Identifiable {
    let heading: HelpHeading
    let children: [HelpOutlineNode]

    var id: Int { heading.blockID }
}

enum HelpMarkdownIndex {
    static func headings(in blocks: [HelpBlock]) -> [HelpHeading] {
        blocks.compactMap { block in
            guard case let .heading(level, title) = block.content, level >= 2 else { return nil }
            return HelpHeading(blockID: block.id, level: level, title: title, outlineTitle: block.outlineTitle)
        }
    }

    static func outline(in blocks: [HelpBlock]) -> [HelpOutlineNode] {
        let headings = headings(in: blocks)
        var index = 0
        return nest(headings, parentLevel: 1, index: &index)
    }

    /// 视口顶部阅读线。章节切换以越过这条线为准，而不是 Lazy 窗口里最靠上的块。
    static let readingPin: CGFloat = 24

    /// 当前可见块所属章节：取文档中最后一个 blockID ≤ 该块的标题。
    static func headingID(covering blockID: Int, in blocks: [HelpBlock]) -> Int? {
        headings(in: blocks).last { $0.blockID <= blockID }?.blockID
    }

    /// Lazy 窗口会保留视口上方很负的 minY。当前章节取刚越过阅读线的块。
    static func headingID(
        covering offsets: [Int: CGFloat],
        pin: CGFloat = readingPin,
        in blocks: [HelpBlock]
    ) -> Int? {
        guard let blockID = readingBlockID(in: offsets, pin: pin) else { return nil }
        return headingID(covering: blockID, in: blocks)
    }

    /// 已越过阅读线的块里，取最靠近阅读线的那一块；若都还在下方，取即将进入的第一块。
    static func readingBlockID(in offsets: [Int: CGFloat], pin: CGFloat = readingPin) -> Int? {
        let passed = offsets.filter { $0.value.isFinite && $0.value <= pin }
        if let current = passed.max(by: { $0.value < $1.value })?.key {
            return current
        }
        return offsets
            .filter { $0.value.isFinite }
            .min(by: { $0.value < $1.value })?
            .key
    }

    private static func nest(
        _ headings: [HelpHeading],
        parentLevel: Int,
        index: inout Int
    ) -> [HelpOutlineNode] {
        var nodes: [HelpOutlineNode] = []
        while index < headings.count {
            let heading = headings[index]
            guard heading.level > parentLevel else { break }
            index += 1
            let children = nest(headings, parentLevel: heading.level, index: &index)
            nodes.append(HelpOutlineNode(heading: heading, children: children))
        }
        return nodes
    }

    static func matchingBlockIDs(query: String, in blocks: [HelpBlock]) -> [Int] {
        let results = HelpSearchIndex(blocks: blocks).search(query)
        return blocks.compactMap { results.ranges[$0.id] == nil ? nil : $0.id }
    }
}

/// 查找和排版使用相同的可见文本，避免 Markdown 标记或链接地址造成范围偏移。
/// `{sf:puzzlepiece.extension}` 换成系统符号；`{sf:circle.fill:green}` 带颜色。
/// `{icon:cyber-eye}`、`{icon:bilibili}` 等内置 SVG 和系统符号一样只占一个字符。
enum HelpInlineText {
    static let symbolToken = try! NSRegularExpression(
        pattern: #"\{(?:sf:([A-Za-z0-9.]+)(?::([a-z]+))?|icon:(cyber-eye|bilibili))\}"#
    )

    static func parse(_ source: String) -> NSAttributedString {
        let text = source.replacingOccurrences(of: "<img\\b[^>]*>", with: "", options: .regularExpression)
        return (try? NSAttributedString(
            markdown: Data(text.utf8),
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? NSAttributedString(string: text)
    }

    /// 与画面替换后的长度一致：每个符号占一个对象替换符，查找不必真的画图标。
    static func searchableString(_ source: String) -> NSString {
        let parsed = parse(source).string as NSString
        return symbolToken.stringByReplacingMatches(
            in: parsed as String, options: [],
            range: NSRange(location: 0, length: parsed.length),
            withTemplate: "\u{FFFC}"
        ) as NSString
    }

    private static func inlineIcon(symbol: String?, asset: String?, font: NSFont, tint: NSColor?) -> NSImage? {
        if let asset, let url = Bundle.module.url(forResource: asset, withExtension: "svg", subdirectory: "Icons"),
           let icon = NSImage(contentsOf: url) {
            // SVG 使用 1em 尺寸。Bilibili 图标自带留白，按原色绘制，不随链接变蓝。
            if asset == "bilibili" {
                let side = font.pointSize * 1.25
                icon.size = NSSize(width: side, height: side)
                icon.isTemplate = false
                return icon
            }
            icon.size = NSSize(width: font.pointSize, height: font.pointSize)
            return painted(icon, maxHeight: font.pointSize, tint: nil)
        }
        let name = symbol ?? (asset == "bilibili" ? "link" : "eye")
        guard let icon = NSImage(systemSymbolName: name, accessibilityDescription: name)?
            .withSymbolConfiguration(.init(pointSize: font.pointSize, weight: .medium)) else { return nil }
        return painted(icon, maxHeight: font.pointSize, tint: tint)
    }

    static func embedSymbols(in text: NSMutableAttributedString, font: NSFont, color: NSColor) {
        let ns = text.string as NSString
        let matches = symbolToken.matches(
            in: text.string, options: [], range: NSRange(location: 0, length: ns.length)
        )
        for match in matches.reversed() {
            let name = match.range(at: 1).location == NSNotFound ? nil : ns.substring(with: match.range(at: 1))
            let tintName = match.range(at: 2).location == NSNotFound ? nil : ns.substring(with: match.range(at: 2))
            let asset = match.range(at: 3).location == NSNotFound ? nil : ns.substring(with: match.range(at: 3))
            let tint = symbolTint(tintName)
            guard let image = inlineIcon(symbol: name, asset: asset, font: font, tint: tint) else { continue }
            let attachment = NSTextAttachment()
            attachment.image = image
            // 附件原点相对文字基线，让图标中心对齐正文大写字母的中线。
            let y = (font.capHeight - image.size.height) / 2
            attachment.bounds = NSRect(origin: NSPoint(x: 0, y: y), size: image.size)
            let chip = NSMutableAttributedString(attachment: attachment)
            let range = NSRange(location: 0, length: chip.length)
            chip.addAttributes([.font: font, .foregroundColor: tint ?? color], range: range)
            if let link = text.attribute(.link, at: match.range.location, effectiveRange: nil) {
                chip.addAttribute(.link, value: link, range: range)
            }
            text.replaceCharacters(in: match.range, with: chip)
        }
    }

    private static func symbolTint(_ name: String?) -> NSColor? {
        switch name {
        case "green": .systemGreen
        case "orange": .systemOrange
        case "gray", "grey": .systemGray
        case "red": .systemRed
        default: nil
        }
    }

    private static func painted(_ symbol: NSImage, maxHeight: CGFloat, tint: NSColor?) -> NSImage {
        let scale = min(1, maxHeight / max(symbol.size.height, 1))
        let size = NSSize(width: symbol.size.width * scale, height: symbol.size.height * scale)
        let rect = NSRect(origin: .zero, size: size)
        let image = NSImage(size: size)
        image.lockFocus()
        symbol.draw(in: rect)
        if let tint {
            tint.set()
            rect.fill(using: .sourceAtop)
        }
        image.unlockFocus()
        image.isTemplate = tint == nil
        return image
    }
}

enum HelpTextPart: Hashable {
    case body
    case item(Int)
    case stanza(Int)
    case cell(Int, Int)
}

/// 标题锚点基于正文而不是目录简称，插入普通段落不会改变已有链接。
struct HelpHeadingAnchors {
    private var links: [Int: String] = [:]
    private var targets: [String: HelpSearchMatch] = [:]

    init(blocks: [HelpBlock] = []) {
        for heading in HelpMarkdownIndex.headings(in: blocks) {
            let text = HelpInlineText.searchableString(heading.title)
            let words = (text as String).lowercased().split(whereSeparator: \.isWhitespace)
            let slug = words.map { word in
                word.filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
            }.filter { !$0.isEmpty }.joined(separator: "-")
            let base = "#" + (slug.isEmpty ? "section" : slug)
            var link = base
            var suffix = 1
            while targets[link] != nil {
                link = "\(base)-\(suffix)"
                suffix += 1
            }
            links[heading.blockID] = link
            targets[link] = HelpSearchMatch(
                blockID: heading.blockID, part: .body,
                range: NSRange(location: 0, length: text.length), isHeadingAnchor: true
            )
        }
    }

    subscript(blockID: Int) -> String? { links[blockID] }

    func resolve(_ reference: String) -> HelpSearchMatch? {
        let link = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        guard link.hasPrefix("#") else { return nil }
        return targets[(link.removingPercentEncoding ?? link).lowercased()]
    }
}

struct HelpSearchMatch: Equatable {
    let blockID: Int
    let part: HelpTextPart
    let range: NSRange
    var isHeadingAnchor = false
}

struct HelpTextHighlights: Equatable {
    var ranges: [NSRange] = []
    var current: NSRange?
}

struct HelpSearchResults {
    var matches: [HelpSearchMatch] = []
    var ranges: [Int: [HelpTextPart: [NSRange]]] = [:]

    func highlights(blockID: Int, part: HelpTextPart, current: HelpSearchMatch?) -> HelpTextHighlights {
        HelpTextHighlights(
            ranges: ranges[blockID]?[part] ?? [],
            current: current?.blockID == blockID && current?.part == part ? current?.range : nil
        )
    }
}

struct HelpSearchIndex {
    private struct Fragment {
        let blockID: Int
        let part: HelpTextPart
        let text: NSString
    }

    private let fragments: [Fragment]

    init(blocks: [HelpBlock]) {
        fragments = blocks.flatMap { block -> [Fragment] in
            func inline(_ text: String, part: HelpTextPart = .body) -> Fragment {
                Fragment(blockID: block.id, part: part, text: HelpInlineText.searchableString(text))
            }
            func literalQuote(_ text: String, attribution: String) -> [Fragment] {
                [
                    Fragment(blockID: block.id, part: .body, text: text as NSString),
                    Fragment(blockID: block.id, part: .item(0), text: attribution as NSString)
                ]
            }
            switch block.content {
            case let .callout(.radio, text):
                guard let credit = block.radioCredit else { return [inline(text)] }
                return [inline(text), inline(credit, part: .item(0))]
            case let .heading(_, text), let .paragraph(text), let .callout(_, text):
                return [inline(text)]
            case let .monologue(monologue):
                var fragments = literalQuote(monologue.original, attribution: monologue.attribution)
                if let caption = block.imageCaption {
                    fragments.append(inline(caption, part: .item(1)))
                }
                return fragments
            case let .poem(text, attribution):
                var fragments = HelpBlock.poemStanzas(text).map { stanza in
                    Fragment(blockID: block.id, part: stanza.part, text: stanza.text as NSString)
                }
                fragments.append(Fragment(blockID: block.id, part: .item(0), text: attribution as NSString))
                if let note = block.poemNote {
                    fragments.append(inline(note, part: .item(1)))
                }
                return fragments
            case let .code(_, text):
                return [Fragment(blockID: block.id, part: .body, text: text as NSString)]
            case let .image(_, alt):
                let body = Fragment(blockID: block.id, part: .body, text: alt as NSString)
                guard let caption = block.imageCaption else { return [body] }
                return [body, inline(caption, part: .item(0))]
            case let .carousel(slides), let .flashbackCarousel(slides), let .imageRow(slides), let .imageGrid(slides):
                let imageFragments = slides.enumerated().map { index, slide in
                    Fragment(blockID: block.id, part: .item(index), text: slide.alt as NSString)
                }
                if let caption = block.imageCaption {
                    return imageFragments + [inline(caption, part: .item(slides.count))]
                }
                return imageFragments
            case let .list(items):
                return items.map { inline($0.text, part: .item($0.id)) }
            case let .chat(messages):
                return messages.map { message in
                    let part = HelpTextPart.item(message.id)
                    if message.isGlitchBubble {
                        return Fragment(blockID: block.id, part: part, text: message.text as NSString)
                    }
                    return inline(message.text, part: part)
                }
            case let .table(rows):
                return rows.enumerated().flatMap { row, cells in
                    cells.enumerated().map { column, text in inline(text, part: .cell(row, column)) }
                }
            }
        }
    }

    func search(_ query: String) -> HelpSearchResults {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var results = HelpSearchResults()
        guard !needle.isEmpty else { return results }
        for fragment in fragments {
            let text = fragment.text
            var start = 0
            while start < text.length {
                let range = text.range(
                    of: needle, options: [.caseInsensitive, .diacriticInsensitive],
                    range: NSRange(location: start, length: text.length - start), locale: .current
                )
                guard range.location != NSNotFound, range.length > 0 else { break }
                results.matches.append(HelpSearchMatch(blockID: fragment.blockID, part: fragment.part, range: range))
                results.ranges[fragment.blockID, default: [:]][fragment.part, default: []].append(range)
                start = NSMaxRange(range)
            }
        }
        return results
    }
}
