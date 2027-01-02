import Foundation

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

    /// 阅读线相对于正文视口，不包含窗口工具栏和搜索栏。
    static func readingPin(for viewportHeight: CGFloat) -> CGFloat {
        viewportHeight * 0.30
    }

    /// 当前可见块所属章节：取文档中最后一个 blockID ≤ 该块的标题。
    static func headingID(covering blockID: Int, in blocks: [HelpBlock]) -> Int? {
        headings(in: blocks).last { $0.blockID <= blockID }?.blockID
    }

    /// Lazy 窗口会保留视口上方很负的 minY。当前章节取刚越过阅读线的块。
    static func headingID(
        covering offsets: [Int: CGFloat],
        pin: CGFloat,
        in blocks: [HelpBlock]
    ) -> Int? {
        guard let blockID = readingBlockID(in: offsets, pin: pin) else { return nil }
        return headingID(covering: blockID, in: blocks)
    }

    /// 已越过阅读线的块里，取最靠近阅读线的那一块；若都还在下方，取即将进入的第一块。
    static func readingBlockID(in offsets: [Int: CGFloat], pin: CGFloat) -> Int? {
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

enum HelpTextPart: Hashable {
    case body
    case item(Int)
    case stanza(Int)
    case cell(Int, Int)
    case footnoteTitle
    case footnote(Int)

    // 浮窗关闭时各组正文不在文档中，搜索统一滚到对应的入口。
    var scrollPart: Self {
        if case .footnote = self { return .footnoteTitle }
        return self
    }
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
            func footnotes() -> [Fragment] {
                block.footnoteGroups.enumerated().map { group, text in
                    inline(text, part: .footnote(group))
                }
            }
            func figureCaption(at index: Int) -> [Fragment] {
                guard let caption = block.imageCaption else { return [] }
                guard !block.footnoteGroups.isEmpty else { return [inline(caption, part: .item(index))] }
                let title = caption.contains(HelpInlineText.footnoteIcon)
                    ? inline(caption, part: .footnoteTitle)
                    : Fragment(blockID: block.id, part: .footnoteTitle, text: caption as NSString)
                return [title] + footnotes()
            }
            func literalQuote(_ text: String, attribution: String) -> [Fragment] {
                [
                    Fragment(blockID: block.id, part: .body, text: text as NSString),
                    Fragment(blockID: block.id, part: .item(0), text: attribution as NSString)
                ]
            }
            switch block.content {
            case .rustyDream, .video:
                return figureCaption(at: 0)
            case .stayAtYourHouse:
                return [inline(HelpStayAtYourHouse.artist)] + figureCaption(at: 0)
            case let .callout(.radio, text):
                var fragments = [inline(text)]
                if let credit = block.radioCredit { fragments.append(inline(credit, part: .item(0))) }
                if let list = block.radioViewingList {
                    fragments.append(inline(list.title, part: .item(1)))
                    fragments.append(inline(list.links, part: .item(2)))
                } else if let viewing = block.furtherViewing {
                    fragments.append(inline(viewing, part: .item(1)))
                }
                return fragments
            case let .blackwall(paragraphs), let .newsprint(paragraphs), let .memoir(paragraphs):
                let fragments = paragraphs.enumerated().map { index, text in inline(text, part: .item(index)) }
                return fragments + figureCaption(at: paragraphs.count)
            case let .paragraph(text):
                if block.imageCaption != nil { return [inline(text)] + figureCaption(at: 0) }
                var fragments = [inline(text)] + footnotes()
                if let reading = block.furtherReading { fragments.append(inline(reading, part: .item(0))) }
                if let viewing = block.furtherViewing { fragments.append(inline(viewing, part: .item(1))) }
                return fragments
            case let .heading(_, text), let .callout(_, text):
                return [inline(text)]
            case let .monologue(monologue):
                return literalQuote(monologue.original, attribution: monologue.attribution)
            case let .authorNote(text, dateline):
                return literalQuote(text, attribution: dateline)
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
            case let .advisory(advisory):
                // 图标的替代文本只供辅助功能使用，查找时定位到可见的正文。
                return [advisory.title, advisory.summary, advisory.warningTitle, advisory.warning, advisory.recommendation]
                    .enumerated().map { index, text in inline(text, part: .item(index)) }
            case let .image(_, alt):
                let body = Fragment(blockID: block.id, part: .body, text: alt as NSString)
                return [body] + figureCaption(at: 0)
            case let .carousel(slides), let .flashbackCarousel(slides), let .imageRow(slides), let .imageGrid(slides):
                let imageFragments = slides.enumerated().map { index, slide in
                    Fragment(blockID: block.id, part: .item(index), text: slide.alt as NSString)
                }
                var fragments = imageFragments + figureCaption(at: slides.count)
                if let viewing = block.furtherReading { fragments.append(inline(viewing, part: .item(slides.count + 1))) }
                return fragments
            case let .list(items):
                return items.map { inline($0.text, part: .item($0.id)) }
            case let .iconLegend(legend):
                // 图标独立绘制，不占标签的查找范围。说明和名称各有自己的滚动目标。
                return legend.entries.flatMap { entry -> [Fragment] in
                    var parts = [inline(entry.label, part: .item(entry.id))]
                    if let detail = entry.detail { parts.append(inline(detail, part: .cell(entry.id, 1))) }
                    return parts
                }
            case let .chat(messages):
                return messages.map { message in
                    let part = HelpTextPart.item(message.id)
                    if message.isGlitchBubble {
                        return Fragment(blockID: block.id, part: part, text: message.text as NSString)
                    }
                    return inline(message.text, part: part)
                } + figureCaption(at: messages.count)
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
