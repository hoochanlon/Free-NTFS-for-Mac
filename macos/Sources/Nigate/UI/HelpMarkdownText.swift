import SwiftUI
import AppKit

/// AppKit 文本：SwiftUI `Text` 的 markdown 链接在 macOS 上不会出手形。
struct HelpMarkdownText: NSViewRepresentable {
    let source: String
    let font: NSFont
    var color: NSColor = .labelColor
    var lineSpacing: CGFloat = 0
    var alignment: NSTextAlignment = .left
    var reportsIdealWidth = false
    var displaysLinkToolTips = true
    var highlights = HelpTextHighlights()
    var isLiteral = false
    var glitchShift: CGFloat = 0
    var glitchTyping: HelpGlitchTyping?

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        var highlights = HelpTextHighlights()
        var isLiteral = false
        var source = ""
        var fontSize: CGFloat = 0
        var lineSpacing: CGFloat = -1
        var alignment: NSTextAlignment = .natural
        var tableMeasurement: HelpTableTextMeasurement?
    }

    func makeNSView(context: Context) -> HelpLinkTextView {
        let view = HelpLinkTextView()
        view.drawsBackground = false
        view.backgroundColor = .clear
        view.isEditable = false
        view.isSelectable = true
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
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .cursor: NSCursor.pointingHand
        ]
        return view
    }

    func updateNSView(_ view: HelpLinkTextView, context: Context) {
        view.displaysLinkToolTips = displaysLinkToolTips
        view.openAnchor = context.environment.openURL
        if view.glitchShift != glitchShift || view.glitchTyping != glitchTyping {
            view.glitchShift = glitchShift
            view.glitchTyping = glitchTyping
            view.needsDisplay = true
        }
        let changed = context.coordinator.source != source
            || context.coordinator.isLiteral != isLiteral
            || context.coordinator.fontSize != font.pointSize
            || context.coordinator.lineSpacing != lineSpacing
            || context.coordinator.alignment != alignment
            || (context.coordinator.tableMeasurement != nil) != reportsIdealWidth
        if changed {
            let parsed = isLiteral ? NSAttributedString(string: source) : HelpInlineText.parse(source)
            let text = Self.attributed(parsed, font: font, color: color, lineSpacing: lineSpacing, alignment: alignment)
            view.textStorage?.setAttributedString(text)
            context.coordinator.isLiteral = isLiteral
            context.coordinator.tableMeasurement = reportsIdealWidth ? HelpTableTextMeasurement(text) : nil
            context.coordinator.source = source
            context.coordinator.fontSize = font.pointSize
            context.coordinator.lineSpacing = lineSpacing
            context.coordinator.alignment = alignment
            view.window?.invalidateCursorRects(for: view)
            view.invalidateIntrinsicContentSize()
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
        return CGSize(width: width, height: max(ceil(used.maxY), minHeight))
    }

    private static func attributed(
        _ parsed: NSAttributedString,
        font: NSFont,
        color: NSColor,
        lineSpacing: CGFloat,
        alignment: NSTextAlignment
    ) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.alignment = alignment
        paragraph.paragraphSpacing = 0
        paragraph.paragraphSpacingBefore = 0
        let result = NSMutableAttributedString(attributedString: parsed)
        let range = NSRange(location: 0, length: result.length)
        guard range.length > 0 else { return result }
        result.addAttribute(.paragraphStyle, value: paragraph, range: range)
        result.enumerateAttributes(in: range, options: []) { attrs, subrange, _ in
            if attrs[.font] == nil {
                result.addAttribute(.font, value: font, range: subrange)
            }
            if attrs[.link] == nil, attrs[.foregroundColor] == nil {
                result.addAttribute(.foregroundColor, value: color, range: subrange)
            }
        }
        HelpInlineText.embedSymbols(in: result, font: font, color: color)
        return result
    }
}

final class HelpLinkTextView: NSTextView {
    var openAnchor: OpenURLAction?
    var glitchShift: CGFloat = 0
    var glitchTyping: HelpGlitchTyping?

    override func draw(_ dirtyRect: NSRect) {
        if let glitchTyping, selectedRange().length == 0,
           let layout = layoutManager, let container = textContainer,
           let context = NSGraphicsContext.current?.cgContext {
            layout.ensureLayout(for: container)
            glitchTyping.draw(in: self, layout: layout, container: container, context: context)
            return
        }
        super.draw(dirtyRect)
        guard glitchShift != 0, selectedRange().length == 0,
              let layout = layoutManager, let container = textContainer,
              let context = NSGraphicsContext.current?.cgContext else { return }

        // 只重绘每行的两条窄带。复用排版后的字形，不改正文、换行和选区。
        let origin = textContainerOrigin
        let shift = glitchShift
        let range = layout.glyphRange(for: container)
        let panel = HelpGlitchBroadcast.panel.cgColor
        let cyan = HelpGlitchBroadcast.cyan.cgColor
        let pink = HelpGlitchBroadcast.pink.cgColor
        layout.enumerateLineFragments(forGlyphRange: range) { line, _, _, glyphs, _ in
            func slice(at fraction: CGFloat, height: CGFloat, dx: CGFloat, tint: CGColor) {
                let y = origin.y + line.minY + (line.height * fraction).rounded()
                let band = CGRect(x: origin.x + line.minX, y: y, width: line.width, height: height)
                guard band.intersects(dirtyRect) else { return }
                context.saveGState()
                context.clip(to: band)
                context.setFillColor(panel)
                context.fill(band)
                context.setShadow(offset: CGSize(width: -dx * 0.65, height: 0), blur: 0, color: tint)
                layout.drawGlyphs(forGlyphRange: glyphs, at: CGPoint(x: origin.x + dx, y: origin.y))
                context.restoreGState()
            }
            slice(at: 0.32 + shift / 80, height: 3, dx: shift, tint: cyan)
            slice(at: 0.67 - shift / 100, height: 2, dx: -shift * 0.75, tint: pink)
        }
    }

    override func clicked(onLink link: Any, at charIndex: Int) {
        let reference = (link as? URL)?.relativeString ?? (link as? String)
        if let reference, reference.hasPrefix("#"), let url = URL(string: reference) {
            openAnchor?(url)
            return
        }
        super.clicked(onLink: link, at: charIndex)
    }

    override func scrollWheel(with event: NSEvent) {
        nextResponder?.scrollWheel(with: event)
    }

    override func resetCursorRects() {
        super.resetCursorRects()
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
