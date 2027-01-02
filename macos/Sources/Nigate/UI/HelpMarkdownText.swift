import SwiftUI
import AppKit

/// AppKit 文本：SwiftUI `Text` 的 markdown 链接在 macOS 上不会出手形。
struct HelpMarkdownText: NSViewRepresentable {
    let source: String
    let font: NSFont
    var color: NSColor = .labelColor
    var lineSpacing: CGFloat = 0
    var paragraphSpacing: CGFloat = 0
    var alignment: NSTextAlignment = .left
    var firstLineIndent: CGFloat = 0
    var alignsLinkList = false
    var tracking: CGFloat = 0
    var preferredLineBreak: Int?
    var balancedWrapWidth: CGFloat?
    var reportsIdealWidth = false
    var allowsSelection = true
    var underlinesLinks = true
    var highlights = HelpTextHighlights()
    var emphasisColor: NSColor?
    var isLiteral = false
    var glitchShift: CGFloat = 0
    var glitchRange: NSRange?
    var headingTear: HelpHeadingTear?
    var headingHeartbeat: HelpHeadingHeartbeat?
    var glitchTyping: HelpGlitchTyping?
    var shatter: HelpShatterFrame?
    var foregroundColors: [NSRange: NSColor] = [:]
    var cyberpunkWordmark: NSImage?
    var onFootnote: ((CGRect) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, NSLayoutManagerDelegate {
        var blockedBreaks = IndexSet()
        var captionLinks: [(start: Int, link: NSRange, measurement: HelpTableTextMeasurement)] = []

        func layoutManager(_ layoutManager: NSLayoutManager, shouldBreakLineByWordBeforeCharacterAt index: Int) -> Bool {
            guard !blockedBreaks.contains(index) else { return false }
            guard let caption = captionLinks.first(where: { NSLocationInRange(index, $0.link) }),
                  index > caption.link.location, let container = layoutManager.textContainers.first else { return true }
            // 只回退标签所在行的断点。若链接本身比整行还宽，后续行仍按系统分词换行。
            return index > caption.start + caption.measurement.firstLineLength(width: container.containerSize.width)
        }

        var highlights = HelpTextHighlights()
        var emphasisColor: NSColor?
        var foregroundColors: [NSRange: NSColor] = [:]
        var isLiteral = false
        var source = ""
        var fontSize: CGFloat = 0
        var lineSpacing: CGFloat = -1
        var paragraphSpacing: CGFloat = 0
        var alignment: NSTextAlignment = .natural
        var firstLineIndent: CGFloat = 0
        var alignsLinkList = false
        var tracking: CGFloat = 0
        var preferredLineBreak: Int?
        var balancedWrapWidth: CGFloat?
        var tableMeasurement: HelpTableTextMeasurement?
    }

    func makeNSView(context: Context) -> HelpLinkTextView {
        let view = HelpLinkTextView()
        view.drawsBackground = false
        view.backgroundColor = .clear
        view.isEditable = false
        // NSTextView 按 visibleRect 注册 I 形光标，不能让范围延伸到相邻插图和空白处。
        view.clipsToBounds = true
        view.isRichText = true
        view.isVerticallyResizable = false
        view.isHorizontallyResizable = false
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.textContainer?.widthTracksTextView = true
        view.textContainer?.heightTracksTextView = false
        view.isAutomaticLinkDetectionEnabled = false
        view.focusRingType = .none
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.linkTextAttributes = [
            .foregroundColor: NSColor.linkColor,
            .cursor: NSCursor.pointingHand
        ]
        return view
    }

    func updateNSView(_ view: HelpLinkTextView, context: Context) {
        let underline = underlinesLinks || context.environment.accessibilityDifferentiateWithoutColor
        let style = underline ? NSUnderlineStyle.single.rawValue : 0
        if view.linkTextAttributes?[.underlineStyle] as? Int != style {
            view.linkTextAttributes?[.underlineStyle] = style
        }
        let selectable = allowsSelection && context.environment.allowsContentTextSelection
        view.interaction = context.environment.isDialogBackgroundLocked ? .disabled
            : (selectable ? .selectable : .linksOnly)
        view.openURL = context.environment.openURL
        view.onFootnote = onFootnote
        view.bindSelection(selectable ? context.environment.helpSelectionBlock : nil)
        // 查找时直接使用 TextKit 字形和高亮；不替换字符串，不改变选区或行高。
        let artwork = highlights.ranges.isEmpty ? cyberpunkWordmark : nil
        if view.cyberpunkWordmark !== artwork {
            view.cyberpunkWordmark = artwork
            view.needsDisplay = true
        }
        if view.glitchShift != glitchShift || view.glitchRange != glitchRange
            || view.headingTear != headingTear || view.headingHeartbeat != headingHeartbeat
            || view.glitchTyping != glitchTyping || view.shatter != shatter {
            if (view.shatter == nil) != (shatter == nil) {
                // 将留白放在文本容器内，让玻璃裂痕能一直延伸到面板边缘。
                view.textContainer?.lineFragmentPadding = shatter == nil ? 0 : 10
                if shatter == nil { view.textContainerInset = .zero }
            }
            view.shatter = shatter
            view.glitchShift = glitchShift
            view.glitchRange = glitchRange
            view.headingTear = headingTear
            view.headingHeartbeat = headingHeartbeat
            view.glitchTyping = glitchTyping
            view.needsDisplay = true
        }
        let changed = context.coordinator.source != source
            || context.coordinator.isLiteral != isLiteral
            || context.coordinator.fontSize != font.pointSize
            || context.coordinator.lineSpacing != lineSpacing
            || context.coordinator.paragraphSpacing != paragraphSpacing
            || context.coordinator.alignment != alignment
            || context.coordinator.firstLineIndent != firstLineIndent
            || context.coordinator.alignsLinkList != alignsLinkList
            || context.coordinator.tracking != tracking
            || context.coordinator.preferredLineBreak != preferredLineBreak
            || context.coordinator.balancedWrapWidth != balancedWrapWidth
            || (context.coordinator.tableMeasurement != nil) != reportsIdealWidth
        if changed {
            let parsed = isLiteral ? NSAttributedString(string: source) : HelpInlineText.parse(source)
            let coordinator = context.coordinator
            let hadCustomBreaks = !coordinator.captionLinks.isEmpty || !coordinator.blockedBreaks.isEmpty
            coordinator.captionLinks.removeAll()
            coordinator.blockedBreaks.removeAll()
            let text = attributed(parsed, coordinator: coordinator)
            if alignment == .center, !isLiteral, balancedWrapWidth == nil, source.contains("](") {
                prepareCaptionLinks(in: text, coordinator: coordinator)
            }
            if let split = preferredLineBreak, split > 0, split < text.length {
                // TextKit 从行尾回溯断点，让第二行保持完整，同时保留原文的搜索和选择范围。
                coordinator.blockedBreaks.insert(integersIn: (split + 1)..<text.length)
            }
            // 屏幕和独立测量容器使用同一套断行规则，不改动其他正文的排版代理。
            let delegate = coordinator.blockedBreaks.isEmpty && coordinator.captionLinks.isEmpty ? nil : coordinator
            if hadCustomBreaks || delegate != nil {
                view.layoutManager?.delegate = delegate
            }
            view.textStorage?.setAttributedString(text)
            coordinator.alignsLinkList = alignsLinkList
            coordinator.preferredLineBreak = preferredLineBreak
            coordinator.balancedWrapWidth = balancedWrapWidth
            coordinator.isLiteral = isLiteral
            coordinator.tableMeasurement = reportsIdealWidth ? HelpTableTextMeasurement(text, delegate: delegate) : nil
            context.coordinator.source = source
            context.coordinator.fontSize = font.pointSize
            context.coordinator.lineSpacing = lineSpacing
            context.coordinator.paragraphSpacing = paragraphSpacing
            context.coordinator.alignment = alignment
            coordinator.firstLineIndent = firstLineIndent
            coordinator.tracking = tracking
            view.window?.invalidateCursorRects(for: view)
            view.invalidateIntrinsicContentSize()
        }
        // 分色只更换临时前景色，不反复替换正文、重排或清空选区。
        if foregroundColors != context.coordinator.foregroundColors || emphasisColor != context.coordinator.emphasisColor
            || (changed && (!foregroundColors.isEmpty || emphasisColor != nil)),
           let layout = view.layoutManager, let storage = view.textStorage {
            let fullRange = NSRange(location: 0, length: storage.length)
            layout.removeTemporaryAttribute(.foregroundColor, forCharacterRange: fullRange)
            if let emphasisColor {
                // 仅着色 Markdown 的单星号引句，双星号结语仍使用正文色。
                storage.enumerateAttribute(.inlinePresentationIntent, in: fullRange) { value, range, _ in
                    guard let raw = value as? UInt, InlinePresentationIntent(rawValue: raw).contains(.emphasized) else { return }
                    layout.addTemporaryAttribute(.foregroundColor, value: emphasisColor, forCharacterRange: range)
                }
            }
            context.coordinator.emphasisColor = emphasisColor
            for (range, color) in foregroundColors where NSMaxRange(range) <= storage.length {
                layout.addTemporaryAttribute(.foregroundColor, value: color, forCharacterRange: range)
            }
            context.coordinator.foregroundColors = foregroundColors
        }
        guard changed || highlights != context.coordinator.highlights else { return }
        context.coordinator.highlights = highlights
        guard let layout = view.layoutManager, let storage = view.textStorage else { return }
        // 临时属性不影响原有链接、选择、复制内容或表格测量。
        layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange: NSRange(location: 0, length: storage.length))
        for range in highlights.ranges where NSMaxRange(range) <= storage.length {
            let color = range == highlights.current ? NSColor.systemOrange.withAlphaComponent(0.68)
                : NSColor.systemYellow.withAlphaComponent(0.33)
            layout.addTemporaryAttribute(.backgroundColor, value: color, forCharacterRange: range)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: HelpLinkTextView, context: Context) -> CGSize? {
        if cyberpunkWordmark != nil, let width = proposal.width, let height = proposal.height,
           width.isFinite, height.isFinite {
            return CGSize(width: width, height: height)
        }
        let minHeight = ceil(font.ascender - font.descender + font.leading + lineSpacing)
        if let measurement = context.coordinator.tableMeasurement {
            return measurement.size(for: proposal.width, minimumHeight: minHeight)
        }
        let proposed = proposal.width ?? nsView.bounds.width
        let width = (proposed.isFinite && proposed > 0) ? proposed : HelpImageLayout.width
        guard let container = nsView.textContainer, let layout = nsView.layoutManager else {
            return CGSize(width: width, height: font.pointSize)
        }
        container.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
        let used = layout.usedRect(for: container)
        if shatter != nil, let height = proposal.height, height.isFinite {
            // 用实际行高居中不同语言的片名，动画、查找高亮和选区共用同一个原点。
            let inset = max(0, (height / 2 - used.midY).rounded(.down))
            if nsView.textContainerInset.height != inset { nsView.textContainerInset.height = inset }
            return CGSize(width: width, height: height)
        }
        let height = max(ceil(used.maxY), minHeight) + 2 * nsView.textContainerInset.height
        return CGSize(width: width, height: height)
    }

    // 逐段识别「标签：链接」，不依赖特定语言、图标或网站，也不改动作者的显式换行。
    private func prepareCaptionLinks(in text: NSAttributedString, coordinator: Coordinator) {
        let string = text.string as NSString
        let full = NSRange(location: 0, length: text.length)
        string.enumerateSubstrings(in: full, options: [.byParagraphs, .substringNotRequired]) { _, range, _, _ in
            var label = NSRange(), link = NSRange()
            guard range.length > 0,
                  text.attribute(.link, at: range.location, longestEffectiveRange: &label, in: range) == nil,
                  NSMaxRange(label) < NSMaxRange(range),
                  text.attribute(.link, at: NSMaxRange(label), longestEffectiveRange: &link, in: range) != nil,
                  NSMaxRange(link) == NSMaxRange(range) else { return }
            let prefix = string.substring(with: label).trimmingCharacters(in: .whitespaces)
            guard prefix.hasSuffix("：") || prefix.hasSuffix(":") else { return }
            let line = HelpTableTextMeasurement(text.attributedSubstring(from: range))
            coordinator.captionLinks.append((range.location, link, line))
            var breaks = protectedBreaks(in: string.substring(with: link))
            breaks.shift(startingAt: 0, by: link.location)
            coordinator.blockedBreaks.formUnion(breaks)
        }
    }

    // TextKit 的断点是 UTF-16 下标。用系统分词保护词内位置，仍由排版器处理避头尾和超宽单词。
    private func protectedBreaks(in string: String) -> IndexSet {
        var blocked = IndexSet()
        func keepTogether(_ range: NSRange) {
            guard range.length > 1 else { return }
            blocked.insert(integersIn: (range.location + 1)..<NSMaxRange(range))
        }
        let text = string as NSString
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: [.byWords, .substringNotRequired]) {
            _, word, _, _ in keepTogether(word)
        }
        // 附件跟随后面的文字，外链箭头跟随前面的文字，连同中间的空格一起保护。
        for match in string.matches(of: /\u{FFFC}\h*\S|\S\h*↗/) {
            keepTogether(NSRange(match.range, in: string))
        }
        return blocked
    }

    // 说明在标题前时从左书名号换行；日文等把说明放在标题后，图标留在标题行。
    private func titleBreak(in text: NSAttributedString, width: CGFloat) -> Int? {
        let string = text.string as NSString
        let title = string.range(of: "《[^》]+》|«[^»]+»|「[^」]+」|‘[^’]+’", options: .regularExpression)
        guard title.location != NSNotFound else { return nil }
        let prefix = NSRange(location: 0, length: title.location)
        let suffix = NSRange(location: NSMaxRange(title), length: string.length - NSMaxRange(title))
        let split: Int
        if string.rangeOfCharacter(from: .alphanumerics, range: prefix).location != NSNotFound {
            split = title.location
        } else if string.rangeOfCharacter(from: .alphanumerics, range: suffix).location != NSNotFound {
            split = string.rangeOfCharacter(from: .whitespaces.inverted, range: suffix).location
        } else {
            return nil
        }
        let first = text.attributedSubstring(from: NSRange(location: 0, length: split))
        let second = text.attributedSubstring(from: NSRange(location: split, length: text.length - split))
        guard first.size().width <= width, second.size().width <= width else { return nil }
        return split
    }

    // 每段以平台图标开头；折行时续行缩进到该视频的标题下方。
    private func alignLinkList(in text: NSMutableAttributedString, paragraph: NSParagraphStyle) {
        let string = text.string as NSString
        let full = NSRange(location: 0, length: text.length)
        let measurement = HelpTableTextMeasurement(text)
        string.enumerateSubstrings(in: full, options: [.byParagraphs, .substringNotRequired]) { _, range, row, _ in
            guard range.length > 1, text.attribute(.attachment, at: range.location, effectiveRange: nil) != nil else { return }
            let rest = NSRange(location: range.location + 1, length: range.length - 1)
            let title = string.rangeOfCharacter(from: .whitespaces.inverted, range: rest).location
            guard title != NSNotFound else { return }
            let style = NSMutableParagraphStyle()
            style.setParagraphStyle(paragraph)
            style.headIndent = measurement.horizontalOffset(at: title)
            text.addAttribute(.paragraphStyle, value: style, range: row)
        }
    }

    private func attributed(_ parsed: NSAttributedString, coordinator: Coordinator) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.alignment = alignment
        paragraph.firstLineHeadIndent = firstLineIndent
        paragraph.paragraphSpacing = paragraphSpacing
        paragraph.paragraphSpacingBefore = 0
        let result = NSMutableAttributedString(attributedString: parsed)
        let range = NSRange(location: 0, length: result.length)
        guard range.length > 0 else { return result }
        if tracking != 0 { result.addAttribute(.kern, value: tracking, range: range) }
        result.enumerateAttributes(in: range, options: []) { attrs, subrange, _ in
            if attrs[.font] == nil {
                result.addAttribute(.font, value: font, range: subrange)
            }
            if attrs[.link] == nil, attrs[.foregroundColor] == nil {
                result.addAttribute(.foregroundColor, value: color, range: subrange)
            }
        }
        HelpInlineText.embedSymbols(in: result, font: font, color: color)
        if cyberpunkWordmark != nil {
            HelpCyberpunkHeading.style(result, font: font)
        }
        // AppKit 按段首字符确定对齐方式，替换图标后再把段落样式应用到附件和正文。
        let renderedRange = NSRange(location: 0, length: result.length)
        result.addAttribute(.paragraphStyle, value: paragraph, range: renderedRange)
        if alignsLinkList {
            alignLinkList(in: result, paragraph: paragraph)
            coordinator.blockedBreaks = protectedBreaks(in: result.string)
            // 让「· 平台 ↗」跟随标题末尾，不单独占行。
            for match in result.string.matches(of: /\S\h+·\h+\S+\h+↗/) {
                let suffix = NSRange(match.range, in: result.string)
                coordinator.blockedBreaks.insert(integersIn: (suffix.location + 1)..<NSMaxRange(suffix))
            }
        }
        if let width = balancedWrapWidth {
            // 各条署名单独排版；不插入换行符，以保留链接和搜索范围。
            (result.string as NSString).enumerateSubstrings(in: renderedRange, options: [.byParagraphs, .substringNotRequired]) {
                _, range, paragraphRange, _ in
                let content = result.attributedSubstring(from: range)
                let local = Coordinator()
                local.blockedBreaks = protectedBreaks(in: content.string)
                let line = HelpTableTextMeasurement(content, delegate: local)
                guard line.idealWidth > width else { return }
                // 试排只测这一段，实际显示和整组测高使用整组的字符位置。
                defer {
                    var breaks = local.blockedBreaks
                    breaks.shift(startingAt: 0, by: range.location)
                    coordinator.blockedBreaks.formUnion(breaks)
                }
                guard line.idealWidth <= 2 * width else { return }
                if let split = titleBreak(in: content, width: width) {
                    // TextKit 从行尾回溯断点，跳过第二行内部的候选位置。
                    local.blockedBreaks.insert(integersIn: (split + 1)..<range.length)
                    return
                }
                // 从宽度中点开始，寻找能容纳两个完整行的最小宽度。
                var target = ceil(line.idealWidth / 2)
                while target < width, !line.fitsInTwoLines(width: target) { target += font.pointSize / 2 }
                guard target < width else { return }
                let style = NSMutableParagraphStyle()
                style.setParagraphStyle(paragraph)
                style.firstLineHeadIndent = (width - target) / 2
                style.headIndent = style.firstLineHeadIndent
                style.tailIndent = -style.headIndent
                result.addAttribute(.paragraphStyle, value: style, range: paragraphRange)
            }
        }
        // 显式的富文本提示优先于 displaysLinkToolTips；只移除气泡，保留链接和正文。
        result.removeAttribute(.toolTip, range: renderedRange)
        return result
    }
}

extension EnvironmentValues {
    @Entry var helpSelectionBlock: HelpSelectionBlock? = nil
}

struct HelpSelectionBlock {
    let selection: HelpTextSelection
    let id: Int
}

/// 每个阅读区独立维护选区；弱引用不妨碍 LazyVStack 回收离屏的文本控件。
@MainActor
final class HelpTextSelection {
    let views = NSHashTable<HelpLinkTextView>.weakObjects()
    private weak var owner: HelpLinkTextView?
    private var anchor = 0
    private var pieces: [Int: String] = [:]
    fileprivate private(set) var spansViews = false
    private weak var menuTextView: NigateTextView?

    func clear() {
        guard owner != nil || spansViews else { return }
        menuTextView?.removeFromSuperview()
        owner = nil
        spansViews = false
        pieces.removeAll()
        for view in views.allObjects where view.selectedRange().length > 0 {
            view.setSelectedRange(NSRange(location: 0, length: 0))
        }
    }

    func begin(in view: HelpLinkTextView, at offset: Int) {
        owner = view
        anchor = offset
        view.setSelectedRange(NSRange(location: offset, length: 0))
    }

    func text(for view: HelpLinkTextView) -> String? {
        guard spansViews, owner === view, !pieces.isEmpty else { return nil }
        return pieces.keys.sorted().compactMap { pieces[$0] }.joined(separator: "\n")
    }

    // NSTextView 的查询、翻译等菜单项在创建时就会读取选文，不能只改拷贝动作。
    // 将完整选文放在右击位置所属窗口中，保留原生菜单及其操作所需的文本视图。
    fileprivate func menu(for event: NSEvent, in view: HelpLinkTextView) -> NSMenu? {
        guard let owner, let text = text(for: owner) else { return nil }
        menuTextView?.removeFromSuperview()
        let source = NigateTextView(frame: view.bounds)
        source.isHidden = true
        source.isEditable = false
        source.isRichText = false
        source.string = text
        view.addSubview(source)
        menuTextView = source
        source.selectAll(nil)
        guard let menu = source.menu(for: event) else { return nil }

        // 未指定目标的操作默认发给第一响应者，它只显示拖选起点所在的段落。
        func routeActions(in menu: NSMenu) {
            for item in menu.items {
                if let submenu = item.submenu { routeActions(in: submenu) }
                guard let action = item.action else { continue }
                if action == #selector(NSTextView.copy(_:)) {
                    item.target = owner
                } else if item.target == nil, source.responds(to: action) {
                    item.target = source
                }
            }
        }
        routeActions(in: menu)
        return menu
    }

    func extend(to point: NSPoint) {
        guard let owner, let window = owner.window else { return }
        // 窗口坐标向上为正。同一块中的列表项、表格按从上到下、从左到右排列。
        let rows = views.allObjects.compactMap { view -> (view: HelpLinkTextView, frame: NSRect)? in
            guard view.window === window, !view.isHiddenOrHasHiddenAncestor, !view.bounds.isEmpty else { return nil }
            return (view, view.convert(view.bounds, to: nil))
        }.sorted { a, b in
            if a.view.blockID != b.view.blockID { return a.view.blockID < b.view.blockID }
            if a.frame.maxY != b.frame.maxY { return a.frame.maxY > b.frame.maxY }
            return a.frame.minX < b.frame.minX
        }
        func distance(_ rect: NSRect) -> (CGFloat, CGFloat) {
            (max(0, rect.minY - point.y, point.y - rect.maxY), max(0, rect.minX - point.x, point.x - rect.maxX))
        }
        guard let start = rows.firstIndex(where: { $0.view === owner }),
              let end = rows.indices.min(by: { distance(rows[$0].frame) < distance(rows[$1].frame) }) else { return }
        let target = rows[end].view
        let local = target.convert(point, from: nil)
        let offset: Int
        if local.y < target.bounds.minY { offset = 0 }
        else if local.y >= target.bounds.maxY { offset = target.string.utf16.count }
        else { offset = target.characterIndexForInsertion(at: local) }

        let forward = (start, anchor) <= (end, offset)
        let (lower, first) = forward ? (start, anchor) : (end, offset)
        let (upper, last) = forward ? (end, offset) : (start, anchor)
        spansViews = start != end
        // 保留滚动时已经离屏的中间段；反向拖回时剔除选区外的段落。
        let ids = rows[lower].view.blockID...rows[upper].view.blockID
        pieces = pieces.filter { ids.contains($0.key) }
        for row in rows { pieces[row.view.blockID] = nil }
        for (index, row) in rows.enumerated() {
            let view = row.view
            guard (lower...upper).contains(index) else {
                if view.selectedRange().length > 0 { view.setSelectedRange(NSRange(location: 0, length: 0)) }
                continue
            }
            let string = view.string as NSString
            let from = index == lower ? min(first, string.length) : 0
            let to = index == upper ? min(last, string.length) : string.length
            let range = NSRange(location: from, length: to - from)
            if range != view.selectedRange() { view.setSelectedRange(range) }
            if spansViews, range.length > 0 {
                let separator = index > lower && rows[index - 1].frame.maxY == row.frame.maxY ? "\t" : "\n"
                let part = string.substring(with: range)
                pieces[view.blockID] = pieces[view.blockID].map { $0 + separator + part } ?? part
            }
        }
    }
}

final class HelpLinkTextView: NigateTextView {
    private weak var selection: HelpTextSelection?
    fileprivate var blockID = 0
    private var trackingSelection = false

    // NSTextView 关闭选择后也会停用原生链接；脚注仍需响应链接，但弹窗背后的正文不能响应。
    enum Interaction { case selectable, linksOnly, disabled }
    private var pressedLink: (url: URL, cancelled: Bool)?
    var interaction: Interaction = .selectable {
        didSet {
            guard interaction != oldValue else { return }
            pressedLink = nil
            if interaction != .selectable, let window, window.firstResponder === self {
                // 让 resignFirstResponder 结束跨段拖选，避免弹窗接管后继续扩选。
                window.makeFirstResponder(nil)
            }
            isSelectable = interaction == .selectable
            window?.invalidateCursorRects(for: self)
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        switch interaction {
        case .disabled: return nil
        case .selectable: return super.hitTest(point)
        case .linksOnly:
            let local = convert(point, from: superview)
            guard !isHiddenOrHasHiddenAncestor, visibleRect.contains(local), link(at: local) != nil else { return nil }
            return self
        }
    }

    override func cursorUpdate(with event: NSEvent) {
        guard isSelectable else { return }
        super.cursorUpdate(with: event)
    }

    func bindSelection(_ block: HelpSelectionBlock?) {
        guard block?.selection !== selection || blockID != (block?.id ?? 0) else { return }
        selection?.views.remove(self)
        selection = block?.selection
        blockID = block?.id ?? 0
        selection?.views.add(self)
    }

    // 插入点在字符右半边时已指向下个字符，链接和选区命中必须看实际字形。
    private func characterAtPoint(_ point: NSPoint) -> Int? {
        guard let layout = layoutManager, let container = textContainer else { return nil }
        let origin = textContainerOrigin
        let local = NSPoint(x: point.x - origin.x, y: point.y - origin.y)
        let glyph = layout.glyphIndex(for: local, in: container)
        guard glyph < layout.numberOfGlyphs,
              layout.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container).contains(local)
        else { return nil }
        return layout.characterIndexForGlyph(at: glyph)
    }

    private func link(at point: NSPoint) -> (url: URL, index: Int)? {
        guard let index = characterAtPoint(point), let storage = textStorage,
              index < storage.length, let value = storage.attribute(.link, at: index, effectiveRange: nil),
              let url = Self.linkURL(value) else { return nil }
        return (url, index)
    }

    private func hitsSharedSelection(_ event: NSEvent) -> Bool {
        guard selection?.spansViews == true, isSelectable, selectedRange().length > 0,
              event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control)),
              let index = characterAtPoint(convert(event.locationInWindow, from: nil)) else { return false }
        return NSLocationInRange(index, selectedRange())
    }

    override var acceptsFirstResponder: Bool {
        // AppKit 在询问菜单前先尝试切换焦点；起点失焦会清空整份跨段选区。
        if let window, window.firstResponder !== self, let event = window.currentEvent,
           event.window === window, hitsSharedSelection(event) { return false }
        return super.acceptsFirstResponder
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        if let selection, selection.spansViews {
            if hitsSharedSelection(event) || event.type == .keyDown {
                if let menu = selection.menu(for: event, in: self) { return menu }
            } else {
                selection.clear()
            }
        }
        return super.menu(for: event)
    }

    private static func linkURL(_ value: Any) -> URL? {
        if let url = value as? URL { return url }
        return (value as? String).flatMap { URL(string: $0) }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        if interaction != .disabled, onFootnote != nil, let event,
           link(at: convert(event.locationInWindow, from: nil))?.url.relativeString == "#footnote" {
            return true
        }
        return super.acceptsFirstMouse(for: event)
    }

    override func mouseDown(with event: NSEvent) {
        pressedLink = nil
        guard interaction != .disabled else { return }
        let point = convert(event.locationInWindow, from: nil)
        let hit = link(at: point)
        let modified = !event.modifierFlags.intersection([.shift, .command, .control, .option]).isEmpty
        // 图标是行内附件，直接跟踪单击，不让 NSTextView 先处理附件拖动或选词。
        if interaction == .linksOnly || (!modified && onFootnote != nil && hit?.url.relativeString == "#footnote") {
            pressedLink = hit.map { ($0.url, event.clickCount != 1) }
            return
        }
        guard isSelectable else { return }
        guard let selection else { return super.mouseDown(with: event) }
        // 保留原生的 Shift 扩选、双击选词和普通链接点击。
        if event.clickCount != 1 || modified || hit != nil {
            if selection.text(for: self) != nil { selection.clear() }
            return super.mouseDown(with: event)
        }
        selection.clear()
        guard window?.makeFirstResponder(self) == true else { return super.mouseDown(with: event) }
        let index = min(characterIndexForInsertion(at: point), string.utf16.count)
        selection.begin(in: self, at: index)
        trackingSelection = true
    }

    override func mouseDragged(with event: NSEvent) {
        if let pressed = pressedLink {
            // 仅脚注图标容许轻微移动；普通链接一旦拖动就取消。
            let isFootnote = onFootnote != nil && pressed.url.relativeString == "#footnote"
            if !isFootnote || link(at: convert(event.locationInWindow, from: nil))?.url != pressed.url {
                pressedLink?.cancelled = true
            }
            return
        }
        guard isSelectable else { return }
        guard trackingSelection else { return super.mouseDragged(with: event) }
        autoscroll(with: event)
        selection?.extend(to: event.locationInWindow)
    }

    override func mouseUp(with event: NSEvent) {
        if let pressed = pressedLink {
            pressedLink = nil
            let point = convert(event.locationInWindow, from: nil)
            guard !pressed.cancelled, visibleRect.contains(point),
                  let hit = link(at: point), hit.url == pressed.url else { return }
            clicked(onLink: hit.url, at: hit.index)
            return
        }
        guard isSelectable else { return }
        guard trackingSelection else { return super.mouseUp(with: event) }
        trackingSelection = false
    }

    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        trackingSelection = false
        selection?.clear()
        return true
    }

    override func selectAll(_ sender: Any?) {
        guard isSelectable else { return }
        selection?.clear()
        super.selectAll(sender)
    }

    override func copy(_ sender: Any?) {
        guard let text = selection?.text(for: self) else { return super.copy(sender) }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    override func validateUserInterfaceItem(_ item: NSValidatedUserInterfaceItem) -> Bool {
        if item.action == #selector(copy(_:)), selection?.text(for: self) != nil { return true }
        return super.validateUserInterfaceItem(item)
    }

    var openURL: OpenURLAction?
    var glitchShift: CGFloat = 0
    var glitchRange: NSRange?
    var headingTear: HelpHeadingTear?
    var headingHeartbeat: HelpHeadingHeartbeat?
    var glitchTyping: HelpGlitchTyping?
    var shatter: HelpShatterFrame?
    var cyberpunkWordmark: NSImage?

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting flag: Bool) {
        let wasSelected = selectedRange().length > 0
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: flag)
        if cyberpunkWordmark != nil, wasSelected != (selectedRange().length > 0) {
            // 选区只会使部分字形失效，切换字标时整行都需要重画。
            needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        if let cyberpunkWordmark, selectedRange().length == 0,
           let layout = layoutManager, let container = textContainer {
            layout.ensureLayout(for: container)
            HelpCyberpunkHeading.draw(cyberpunkWordmark, in: self, layout: layout, container: container)
            return
        }
        if let shatter, shatter != .still, selectedRange().length == 0,
           let layout = layoutManager, let container = textContainer,
           let context = NSGraphicsContext.current?.cgContext {
            layout.ensureLayout(for: container)
            shatter.draw(in: bounds, origin: textContainerOrigin, layout: layout, container: container, context: context)
            return
        }
        if let glitchTyping, selectedRange().length == 0,
           let layout = layoutManager, let container = textContainer,
           let context = NSGraphicsContext.current?.cgContext {
            layout.ensureLayout(for: container)
            glitchTyping.draw(in: self, layout: layout, container: container, context: context)
            return
        }
        if headingTear != nil || headingHeartbeat != nil, selectedRange().length == 0,
           let layout = layoutManager, let container = textContainer,
           let context = NSGraphicsContext.current?.cgContext {
            layout.ensureLayout(for: container)
            let origin = textContainerOrigin
            let all = layout.glyphRange(for: container)
            func glyphs(for range: NSRange) -> NSRange? {
                guard NSMaxRange(range) <= string.utf16.count else { return nil }
                return layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            }
            let tear = headingTear.flatMap { glyphs(for: $0.range) }
            let heartbeat = headingHeartbeat.flatMap { glyphs(for: $0.range) }
            // 先按译文中的实际位置跳过两个动效词，其他字形只绘制一次。
            let targets = [tear, heartbeat].compactMap { $0 }.sorted { $0.location < $1.location }
            var cursor = all.location
            for target in targets {
                if target.location > cursor {
                    layout.drawGlyphs(forGlyphRange: NSRange(location: cursor, length: target.location - cursor), at: origin)
                }
                cursor = max(cursor, NSMaxRange(target))
            }
            if cursor < NSMaxRange(all) {
                layout.drawGlyphs(forGlyphRange: NSRange(location: cursor, length: NSMaxRange(all) - cursor), at: origin)
            }
            if let tear {
                headingTear?.draw(target: tear, origin: origin, layout: layout, container: container, context: context)
            }
            if let heartbeat {
                headingHeartbeat?.draw(target: heartbeat, origin: origin, layout: layout, container: container, context: context)
            }
        } else {
            super.draw(dirtyRect)
        }
        guard glitchShift != 0, selectedRange().length == 0,
              let layout = layoutManager, let container = textContainer,
              let context = NSGraphicsContext.current?.cgContext else { return }

        // 只重绘每行的两条窄带。复用排版后的字形，不改正文、换行和选区。
        let origin = textContainerOrigin
        let range: NSRange
        if let glitchRange {
            guard glitchRange.length > 0, NSMaxRange(glitchRange) <= string.utf16.count else { return }
            range = layout.glyphRange(forCharacterRange: glitchRange, actualCharacterRange: nil)
        } else {
            range = layout.glyphRange(for: container)
        }
        // 标题没有广播底板，保留正常字形，只在目标词的行内范围叠加残影。
        let localized = glitchRange != nil
        let shift = localized ? glitchShift * 0.7 : glitchShift
        let cyan = HelpGlitchBroadcast.cyan.cgColor
        let pink = HelpGlitchBroadcast.pink.cgColor
        layout.enumerateLineFragments(forGlyphRange: range) { line, _, _, lineGlyphs, _ in
            let glyphs = NSIntersectionRange(lineGlyphs, range)
            guard glyphs.length > 0 else { return }
            let bounds = localized ? layout.boundingRect(forGlyphRange: glyphs, in: container) : line
            func slice(at fraction: CGFloat, height: CGFloat, dx: CGFloat, tint: CGColor) {
                let y = origin.y + line.minY + (line.height * fraction).rounded()
                let band = CGRect(x: origin.x + bounds.minX, y: y, width: bounds.width, height: height)
                guard band.intersects(dirtyRect) else { return }
                context.saveGState()
                context.clip(to: band)
                if !localized {
                    context.setFillColor(HelpGlitchBroadcast.panel.cgColor)
                    context.fill(band)
                }
                context.setShadow(offset: CGSize(width: -dx * (localized ? 1.6 : 0.65), height: 0), blur: 0, color: tint)
                layout.drawGlyphs(forGlyphRange: glyphs, at: CGPoint(x: origin.x + dx, y: origin.y))
                context.restoreGState()
            }
            slice(at: 0.32 + shift / 80, height: 3, dx: shift, tint: cyan)
            slice(at: 0.67 - shift / 100, height: 2, dx: -shift * 0.75, tint: pink)
        }
    }

    var onFootnote: ((CGRect) -> Void)?

    override func clicked(onLink link: Any, at charIndex: Int) {
        guard interaction != .disabled else { return }
        if let url = Self.linkURL(link), interaction == .linksOnly || url.relativeString.hasPrefix("#") {
            // 用折行后的实际字形定位浮窗，不把脚注当作目录跳转。
            if url.relativeString == "#footnote", let onFootnote, let layout = layoutManager,
               let container = textContainer, charIndex >= 0, charIndex < string.utf16.count {
                let glyph = layout.glyphIndexForCharacter(at: charIndex)
                let rect = layout.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
                onFootnote(rect.offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y))
                return
            }
            openURL?(url)
            return
        }
        super.clicked(onLink: link, at: charIndex)
    }

    override func scrollWheel(with event: NSEvent) {
        nextResponder?.scrollWheel(with: event)
    }

    override func resetCursorRects() {
        guard interaction != .disabled else { return }
        if isSelectable { super.resetCursorRects() }
        guard let storage = textStorage, let layout = layoutManager, let container = textContainer else { return }
        let full = NSRange(location: 0, length: storage.length)
        storage.enumerateAttribute(.link, in: full) { value, range, _ in
            guard value != nil else { return }
            let glyphs = layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            layout.enumerateEnclosingRects(
                forGlyphRange: glyphs,
                withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                in: container
            ) { rect, _ in
                self.addCursorRect(rect, cursor: .pointingHand)
            }
        }
    }
}
