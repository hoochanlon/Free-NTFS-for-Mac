import SwiftUI
import AppKit

/// 逐字绘制时始终保留完整的 TextKit 排版，光标和跳动都不参与尺寸计算。
struct HelpGlitchTyping: Equatable {
    let frame: Frame
    let isRight: Bool

    struct Frame: Equatable {
        // 出字时决定方向和力度，重绘同一帧时不重新抽取，避免文字无故闪动。
        private(set) var offsets: [CGPoint] = []

        mutating func advance(to count: Int) {
            for index in offsets.indices where offsets[index] != .zero {
                let dy = -offsets[index].y * CGFloat.random(in: 0.25...0.55)
                offsets[index] = abs(dy) < 0.7 ? .zero : CGPoint(x: 0, y: dy)
            }
            while offsets.count < count {
                let strong = Int.random(in: 0..<5) == 0
                let height = strong ? CGFloat.random(in: 3.5...4.5) : CGFloat.random(in: 0...2.8)
                let dx = strong ? CGFloat.random(in: -1.5...1.5) : 0
                offsets.append(CGPoint(x: dx, y: Bool.random() ? height : -height))
            }
        }
    }

    static let leftDelayMS = 50
    static let rightDelayMS = 180
    static let maxTypingMS = 820

    static func cadence(length: Int) -> [(visible: Int, untilMS: Int)] {
        guard length > 0 else { return [] }
        let steps = min(length, 32)
        var elapsed = 0
        var frames: [(visible: Int, untilMS: Int)] = []
        var pauseAt = Int.random(in: 2...5)
        for step in 1...steps {
            let visible = step * length / steps
            elapsed += Int.random(in: 14...36)
            frames.append((visible, elapsed))
            if step == pauseAt || step == steps {
                // 连打几字后停一拍，期间只让字回弹，不把字悬在最高点。
                elapsed += step == steps ? 35 : Int.random(in: 35...85)
                frames.append((visible, elapsed))
                pauseAt += Int.random(in: 2...5)
            }
        }
        // 即使右侧是长译文，也至少留出 800 ms 显示完整的一句。
        let duration = min(elapsed, maxTypingMS)
        return frames.map { ($0.visible, $0.untilMS * duration / elapsed) }
    }

    @MainActor
    func draw(in view: NSTextView, layout: NSLayoutManager, container: NSTextContainer, context: CGContext) {
        let origin = view.textContainerOrigin
        let accent = isRight ? HelpGlitchBroadcast.pink : HelpGlitchBroadcast.cyan
        var start = 0
        for (index, character) in view.string.enumerated() {
            let range = NSRange(location: start, length: character.utf16.count)
            let glyphs = layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            start = NSMaxRange(range)
            if index == frame.offsets.count {
                let cell = layout.boundingRect(forGlyphRange: glyphs, in: container)
                context.setFillColor(accent.cgColor)
                context.fill(CGRect(x: origin.x + cell.minX, y: origin.y + cell.minY + 2,
                                    width: 3, height: max(1, cell.height - 4)))
                break
            }

            let offset = frame.offsets[index]
            context.saveGState()
            if abs(offset.y) >= 1 {
                context.setShadow(offset: CGSize(width: offset.y * 0.7, height: 0), blur: 0, color: accent.cgColor)
            }
            layout.drawGlyphs(forGlyphRange: glyphs, at: CGPoint(x: origin.x + offset.x, y: origin.y + offset.y))
            context.restoreGState()
        }
    }
}

let helpGlitchShifts: [CGFloat] = [3, -6, 8, -6, 8, 2, -1, 0]

/// 气泡、插图和广播依次撕裂，静止期间不逐帧刷新。
private struct HelpGlitchPulse<Content: View>: View {
    let delayMilliseconds: Int
    let paused: Bool
    var typingLength = 0
    var leadSteps = 0
    @ViewBuilder let content: (CGFloat, HelpGlitchTyping.Frame?, Int?) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState
    @State private var step: Int?
    @State private var typingFrame: HelpGlitchTyping.Frame? = .init()

    var body: some View {
        let animate = !reduceMotion && activeState != .inactive && !paused
        let activeStep = animate ? step : nil
        let shiftIndex = (activeStep ?? -1) - leadSteps
        let shift = helpGlitchShifts.indices.contains(shiftIndex) ? helpGlitchShifts[shiftIndex] : 0
        content(shift, animate && typingLength > 0 ? typingFrame : nil, activeStep)
            .task(id: animate) {
                step = nil
                guard animate else {
                    typingFrame = nil
                    return
                }
                let clock = ContinuousClock()
                do {
                    try await Task.sleep(for: .milliseconds(delayMilliseconds))
                    // 每次入场各自生成节奏；按绝对时间推进，不累积每帧调度误差。
                    if typingLength > 0, var frame = typingFrame {
                        let start = clock.now
                        for step in HelpGlitchTyping.cadence(length: typingLength) {
                            frame.advance(to: step.visible)
                            typingFrame = frame
                            try await clock.sleep(until: start + .milliseconds(step.untilMS))
                        }
                        typingFrame = nil
                    }
                    while !Task.isCancelled {
                        let nextPulse = clock.now + .milliseconds(3520)
                        // 可选的前导帧和撕裂共用时钟；末尾的零位由静止状态接管。
                        for index in 0..<(leadSteps + helpGlitchShifts.count - 1) {
                            step = index
                            try await Task.sleep(for: .milliseconds(65))
                        }
                        step = nil
                        try await clock.sleep(until: nextPulse)
                    }
                } catch { return }
            }
    }
}

/// 手册里的 collapse 标记：沿同一条锯齿裂缝撕开字形，两半反向错位再回弹。
struct HelpHeadingTear: Equatable {
    let range: NSRange
    private let pull: CGFloat

    static let leadSteps = 3
    // 先绷紧、突然拉开，短暂停留后反向回弹。结束后交还给正常文本绘制。
    private static let pulls: [CGFloat] = [0.14, 0.32, 1, 0.94, 0.78, -0.5, 0.42, 0.2, -0.1]
    private static let seam: [CGFloat] = [0.55, 0.46, 0.52, 0.42, 0.56, 0.51, 0.59, 0.45, 0.53]

    init?(range: NSRange, step: Int) {
        guard Self.pulls.indices.contains(step) else { return nil }
        self.range = range
        pull = Self.pulls[step]
    }

    func offset(upper: Bool, in bounds: CGRect) -> CGPoint {
        let dx = min(bounds.height * 0.22, bounds.width * 0.2) * pull
        let dy = bounds.height * 0.08 * abs(pull)
        return upper ? CGPoint(x: -dx, y: -dy) : CGPoint(x: dx, y: dy)
    }

    @MainActor
    func draw(
        target: NSRange,
        origin: CGPoint,
        layout: NSLayoutManager,
        container: NSTextContainer,
        context: CGContext
    ) {
        layout.enumerateLineFragments(forGlyphRange: target) { line, _, _, lineGlyphs, _ in
            let glyphs = NSIntersectionRange(lineGlyphs, target)
            guard glyphs.length > 0 else { return }
            let rect = layout.boundingRect(forGlyphRange: glyphs, in: container)
            let bounds = CGRect(x: origin.x + rect.minX, y: origin.y + line.minY,
                                width: rect.width, height: line.height)
            guard !bounds.isEmpty else { return }
            // 锯齿随字号缩放，同一行的两半共用切口，回弹时不会换一条裂缝。
            let segments = max(1, Int((bounds.width / (bounds.height * 0.2)).rounded()))
            let cut = (0...segments).map { index in
                CGPoint(x: bounds.minX + bounds.width * CGFloat(index) / CGFloat(segments),
                        y: bounds.minY + bounds.height * Self.seam[index % Self.seam.count])
            }
            for upper in [true, false] {
                let shift = offset(upper: upper, in: bounds)
                let edge = upper ? bounds.minY : bounds.maxY
                let tint = upper ? HelpGlitchBroadcast.cyan : HelpGlitchBroadcast.pink
                context.saveGState()
                // 先固定词框，再让切口随字形移动，避免残影越过连接词或相邻行。
                context.clip(to: bounds)
                context.translateBy(x: shift.x, y: shift.y)
                context.beginPath()
                context.addLines(between: cut)
                context.addLine(to: CGPoint(x: bounds.maxX, y: edge))
                context.addLine(to: CGPoint(x: bounds.minX, y: edge))
                context.closePath()
                context.clip()
                context.setShadow(offset: CGSize(width: -shift.x * 0.35, height: 0), blur: 0, color: tint.cgColor)
                layout.drawGlyphs(forGlyphRange: glyphs, at: origin)
                context.restoreGState()
            }
        }
    }
}

/// 指定标题字符的心跳：只重绘该字，缩放和血色霓虹同时脉冲，不改变标题排版尺寸。
struct HelpHeadingHeartbeat: Equatable {
    let range: NSRange
    let color: NSColor
    private let scale: CGFloat
    private let glow: CGFloat

    private static let scales: [CGFloat] = [1.01, 1.04, 1.13, 1.08, 1.03, 1.0, 1.01, 1.0]
    private static let glows: [CGFloat] = [0.8, 1.6, 4.2, 3.2, 1.8, 0.7, 0.4, 0.2]

    init?(range: NSRange, step: Int, color: NSColor) {
        guard Self.scales.indices.contains(step) else { return nil }
        self.range = range
        self.color = color
        scale = Self.scales[step]
        glow = Self.glows[step]
    }

    static func == (lhs: HelpHeadingHeartbeat, rhs: HelpHeadingHeartbeat) -> Bool {
        lhs.range == rhs.range && lhs.scale == rhs.scale && lhs.glow == rhs.glow && lhs.color.isEqual(rhs.color)
    }

    @MainActor
    func draw(
        target: NSRange,
        origin: CGPoint,
        layout: NSLayoutManager,
        container: NSTextContainer,
        context: CGContext
    ) {
        layout.enumerateLineFragments(forGlyphRange: target) { _, _, _, lineGlyphs, _ in
            let glyphs = NSIntersectionRange(lineGlyphs, target)
            guard glyphs.length > 0 else { return }
            let rect = layout.boundingRect(forGlyphRange: glyphs, in: container)
            guard !rect.isEmpty else { return }
            let center = CGPoint(x: origin.x + rect.midX, y: origin.y + rect.midY)
            context.saveGState()
            context.translateBy(x: center.x, y: center.y)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -center.x, y: -center.y)
            context.setShadow(
                offset: .zero, blur: glow,
                color: color.withAlphaComponent(0.42 + glow / 14).cgColor
            )
            layout.drawGlyphs(forGlyphRange: glyphs, at: origin)
            context.restoreGState()
        }
    }
}

/// 字标只替换这一行的绘制，目录、链接、辅助功能和选区仍使用完整的章节标题。
struct HelpCyberpunkHeading: View {
    let source: String
    let highlights: HelpTextHighlights
    private let image: NSImage

    private static let latinSuffix = "Cyberpunk 2027"
    private static let wordmarkDirectory = "cyberpunk2027/wordmarks"

    // 只匹配已知特别篇。下载卡和正文章节共用同一份字标映射。
    private static func wordmark(for title: String) -> (file: String, textWidthUnits: CGFloat)? {
        switch title {
        case "特别篇：赛博朋克 2027": ("wordmark-2027.svg", 8.8)
        case "特別篇：電馭叛客 2027": ("wordmark-2027-zh-TW.svg", 8.8)
        case "特別編：サイバーパンク 2027": ("wordmark-2027-ja.svg", 13.8)
        case "Special Feature: Cyberpunk 2027", "특별편: Cyberpunk 2027",
             "Spezial: Cyberpunk 2027", "Édition spéciale : Cyberpunk 2027",
             "Especial: Cyberpunk 2027", "Спецвыпуск: Cyberpunk 2027", "Спецвипуск: Cyberpunk 2027":
            ("wordmark-2027-en.svg", 11.3)
        default: nil
        }
    }

    // 查找或选中时显示原文，按字标为单行标题预留宽度（以字号为单位）。
    private let textWidthUnits: CGFloat

    // 多个译本共用字标。只缓存成功的加载，替换或移除资源包时主动失效。
    private static var artworkCache: [URL: NSImage] = [:]

    static func resetArtwork() { artworkCache.removeAll() }

    // 仅下载卡使用随应用分发的字标，不改变未安装时正文的资源可见性。
    static func cardArtwork(for title: String) -> NSImage? {
        guard let mark = wordmark(for: title) else { return nil }
        let url = Bundle.module.url(forResource: mark.file, withExtension: nil,
                                    subdirectory: "Help/\(wordmarkDirectory)")
        return loadArtwork(url)
    }

    private static func loadArtwork(_ url: URL?) -> NSImage? {
        guard let url else { return nil }
        if let cached = artworkCache[url] { return cached }
        guard let image = NSImage(contentsOf: url), image.isValid else { return nil }
        artworkCache[url] = image
        return image
    }

    init?(source: String, highlights: HelpTextHighlights) {
        guard let mark = Self.wordmark(for: source),
              let image = Self.loadArtwork(HelpImageLayout.url(for: "\(Self.wordmarkDirectory)/\(mark.file)"))
        else { return nil }
        textWidthUnits = mark.textWidthUnits
        self.source = source
        self.highlights = highlights
        self.image = image
    }

    var body: some View {
        Color.clear
            .aspectRatio(5, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let size = proxy.size
                    HelpMarkdownText(
                        source: source, font: .monospacedSystemFont(ofSize: max(1, size.width / textWidthUnits), weight: .bold),
                        alignment: .center, highlights: highlights, isLiteral: true, cyberpunkWordmark: image
                    )
                    .frame(width: size.width, height: size.height)
                }
            }
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
    }

    private static let singleLinePrefix = NSRange(location: 0, length: "特别篇：".utf16.count)

    static func style(_ text: NSMutableAttributedString, font: NSFont) {
        // 前缀长短随译文变化，按实测宽度缩放，使查找和选取时的原文仍在一行内。
        let prefix: NSRange
        var size = font.pointSize * 0.38
        if text.string.hasSuffix(latinSuffix) {
            prefix = NSRange(location: 0, length: text.length - latinSuffix.utf16.count)
            let label = (text.string as NSString).substring(with: prefix)
            let width = label.size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: .heavy)]).width
            size *= min(1, font.pointSize * 2.4 / max(1, width))
        } else {
            prefix = singleLinePrefix
        }
        text.addAttributes([
            .font: NSFont.systemFont(ofSize: size, weight: .heavy),
            .baselineOffset: font.pointSize * 0.28
        ], range: prefix)
    }

    static func draw(_ image: NSImage, in view: NSTextView, layout: NSLayoutManager, container: NSTextContainer) {
        let usesSingleLineTag = !view.string.hasSuffix(latinSuffix)
        let tagWidth: CGFloat
        if usesSingleLineTag {
            let glyphs = layout.glyphRange(forCharacterRange: singleLinePrefix, actualCharacterRange: nil)
            tagWidth = layout.boundingRect(forGlyphRange: glyphs, in: container).maxX + view.textContainerOrigin.x
        } else {
            // 使用英文图稿的译本共用双行标签，不随本地化前缀的字数改变字标大小。
            tagWidth = view.bounds.width * 0.225
        }
        let width = view.bounds.width - tagWidth
        guard width > 0 else { return }
        let height = width * image.size.height / image.size.width
        let artwork = CGRect(x: tagWidth, y: view.bounds.midY - height / 2, width: width, height: height)
        image.draw(in: artwork, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)

        let heightOfTag = view.bounds.height * (usesSingleLineTag ? 0.38 : 0.5)
        let tag = CGRect(x: 0, y: view.bounds.midY - heightOfTag / 2, width: tagWidth, height: heightOfTag)
        let cut = heightOfTag * 0.22
        let path = NSBezierPath()
        path.move(to: CGPoint(x: cut, y: tag.minY))
        path.line(to: CGPoint(x: tag.maxX, y: tag.minY))
        path.line(to: CGPoint(x: tag.maxX - cut, y: tag.maxY))
        path.line(to: CGPoint(x: 0, y: tag.maxY))
        path.close()
        NSColor(srgbRed: 0.03, green: 0.08, blue: 0.15, alpha: 1).setFill()
        path.fill()
        let lines = usesSingleLineTag ? [(view.string as NSString).substring(with: singleLinePrefix)] : ["SPECIAL", "FEATURE:"]
        let lineHeight = heightOfTag / CGFloat(lines.count)
        for (index, line) in lines.enumerated() {
            let caption = NSAttributedString(string: line, attributes: [
                .font: NSFont.systemFont(ofSize: lineHeight * (usesSingleLineTag ? 0.55 : 0.67), weight: .heavy),
                .foregroundColor: NSColor(srgbRed: 0.12, green: 0.96, blue: 1, alpha: 1),
                .obliqueness: 0.15
            ])
            let size = caption.size()
            let offset = usesSingleLineTag ? cut / 2 : (index == 0 ? cut / 4 : -cut / 4)
            let y = tag.minY + (CGFloat(index) + 0.5) * lineHeight
            caption.draw(at: CGPoint(x: tag.midX - size.width / 2 + offset, y: y - size.height / 2))
        }
    }
}

/// 保留原有标题排版，只让标出的词先于下方的关键词短暂错帧。
struct HelpGlitchHeading: View {
    let source: String
    let font: NSFont
    let effect: HelpHeadingEffect
    let highlights: HelpTextHighlights
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isDialogBackgroundLocked) private var locked
    @State private var hovering = false

    static func colors(for effect: HelpHeadingEffect, scheme: ColorScheme) -> [NSRange: NSColor] {
        let dark = scheme == .dark
        var colors = [effect.glitch: HelpGlitchBroadcast.pink]
        if let range = effect.collapse {
            colors[range] = dark
                ? NSColor(srgbRed: 54 / 255, green: 229 / 255, blue: 245 / 255, alpha: 1)
                : NSColor(srgbRed: 0, green: 124 / 255, blue: 145 / 255, alpha: 1)
        }
        if let range = effect.heartbeat {
            colors[range] = dark
                ? NSColor(srgbRed: 1, green: 48 / 255, blue: 86 / 255, alpha: 1)
                : NSColor(srgbRed: 184 / 255, green: 12 / 255, blue: 52 / 255, alpha: 1)
        }
        return colors
    }

    var body: some View {
        let searching = !highlights.ranges.isEmpty
        let colors = searching ? [:] : Self.colors(for: effect, scheme: colorScheme)
        HelpGlitchPulse(
            delayMilliseconds: 0, paused: hovering || locked || searching,
            leadSteps: effect.collapse == nil ? 0 : HelpHeadingTear.leadSteps
        ) { shift, _, step in
            let tear = step.flatMap { frame in
                effect.collapse.flatMap { HelpHeadingTear(range: $0, step: frame) }
            }
            let heartbeat = step.flatMap { frame -> HelpHeadingHeartbeat? in
                guard let range = effect.heartbeat, let color = colors[range] else { return nil }
                let heartbeatStep = effect.collapse == nil ? frame : frame - HelpHeadingTear.leadSteps
                return HelpHeadingHeartbeat(range: range, step: heartbeatStep, color: color)
            }
            HelpMarkdownText(
                source: source, font: font, highlights: highlights,
                glitchShift: shift, glitchRange: effect.glitch, headingTear: tear,
                headingHeartbeat: heartbeat, foregroundColors: colors
            )
        }
        .onHover { hovering = $0 }
    }
}

/// 轮播图与双行片名共用换片节奏和撕裂带，分别用 SwiftUI 与 TextKit 绘制。
enum HelpFlashbackTransition {
    static let interval = Duration.milliseconds(65)
    static let echoStart = 2
    static func echoOpacity(_ shift: CGFloat) -> CGFloat { abs(shift) * 0.055 }

    static func bands(in bounds: CGRect, shift: CGFloat) -> [(rect: CGRect, dx: CGFloat)] {
        let displacement = shift * bounds.width / HelpImageLayout.width
        func tear(_ top: CGFloat, _ height: CGFloat, _ strength: CGFloat) -> (CGRect, CGFloat) {
            let y = bounds.minY + (top + shift * 0.003) * bounds.height
            let rect = CGRect(x: bounds.minX, y: y, width: bounds.width, height: max(1, height * bounds.height))
            return (rect, displacement * strength)
        }
        return [tear(0.18, 0.012, -1.1), tear(0.34, 0.065, 1.8), tear(0.41, 0.016, -2.4),
                tear(0.56, 0.042, -1.5), tear(0.73, 0.009, 2.1)]
    }

    @MainActor
    static func drawLayer(in bounds: CGRect, shift: CGFloat, context: CGContext, isEcho: Bool = false,
                          draw: () -> Void) {
        guard shift != 0 else { draw(); return }
        let strips = bands(in: bounds, shift: shift)
        // 从整幅画面挖掉撕裂带，文字和玻璃共用同一个横向位移。
        context.saveGState()
        context.beginPath()
        context.addRect(bounds)
        for strip in strips { context.addRect(strip.rect) }
        context.clip(using: .evenOdd)
        draw()
        context.restoreGState()

        for (rect, dx) in strips {
            context.saveGState()
            context.clip(to: rect)
            let tint = dx > 0 ? HelpGlitchBroadcast.cyan : HelpGlitchBroadcast.pink
            if !isEcho {
                // 暗底没有可供错位的纹理，让同一条色带横贯两端，切边随脉冲换向。
                context.setFillColor(tint.withAlphaComponent(abs(shift) * 0.014).cgColor)
                context.fill(rect)
                let edgeY = dx > 0 ? rect.minY : rect.maxY - 0.7
                context.setFillColor(tint.withAlphaComponent(abs(shift) * 0.028).cgColor)
                context.fill(CGRect(x: rect.minX, y: edgeY, width: rect.width, height: 0.7))
            }
            context.translateBy(x: dx, y: 0)
            // 主画面位于 dx，青粉色副本与轮播一样位于 -dx / 2。
            context.setShadow(offset: CGSize(width: -1.5 * dx, height: 0), blur: 0,
                              color: tint.withAlphaComponent(abs(shift) * 0.05).cgColor)
            draw()
            context.restoreGState()
        }
    }
}

/// 闪回轮播的当前画面与残影共用撕裂带与青、粉色通道偏移。
private struct HelpGlitchFrame: View {
    let image: NSImage
    let shift: CGFloat

    var body: some View {
        let source = Image(nsImage: image).interpolation(.high)
        let cyan = Color(nsColor: HelpGlitchBroadcast.cyan)
        let pink = Color(nsColor: HelpGlitchBroadcast.pink)
        source.resizable()
            .overlay {
                if shift != 0 {
                    Canvas { context, size in
                        let original = context.resolve(source)
                        let bounds = CGRect(origin: .zero, size: size)
                        // 只重绘撕裂带；底图留在原位，横移时边缘也不会露白。
                        for (rect, dx) in HelpFlashbackTransition.bands(in: bounds, shift: shift) {
                            var strip = context
                            strip.clip(to: Path(rect))
                            strip.draw(original, in: bounds.offsetBy(dx: dx, dy: 0))
                            strip.blendMode = .screen
                            strip.opacity = Double(abs(shift)) * 0.05
                            strip.addFilter(.colorMultiply(dx > 0 ? cyan : pink))
                            strip.draw(original, in: bounds.offsetBy(dx: -dx * 0.5, dy: 0))
                        }
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .brightness(-Double(abs(shift)) * 0.012)
    }
}

/// 只在换片时播放一次故障脉冲，静止期间不重绘画面。
struct HelpFlashbackSlides: View {
    let urls: [URL?]
    let selection: Int
    let animate: Bool

    @State private var images: [NSImage?] = []
    @State private var lastSelection: Int?
    @State private var echo: Int?
    @State private var shift: CGFloat = 0

    var body: some View {
        // 统一画框尺寸，让原图和闪回残影都拉伸到同一边界。
        ZStack {
            Color.clear
            ForEach(images.indices, id: \.self) { index in
                if let image = images[index] {
                    let selected = index == selection
                    let ghost = animate && index == echo && !selected
                    let offset = animate && selected ? shift : 0
                    HelpGlitchFrame(image: image, shift: ghost ? -shift : offset)
                        .offset(x: ghost ? -shift : 0)
                        .opacity(ghost ? Double(HelpFlashbackTransition.echoOpacity(shift)) : (selected ? 1 : 0))
                        .zIndex(ghost ? 1 : 0)
                }
            }
        }
        .aspectRatio(HelpImageLayout.flashbackAspectRatio, contentMode: .fit)
        .frame(maxWidth: HelpImageLayout.width)
        .modifier(HelpInlineMediaStyle())
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: urls, initial: true) { _, urls in
            images = urls.map { $0.flatMap(NSImage.init(contentsOf:)) }
            lastSelection = selection
        }
        .task(id: selection) {
            let previous = lastSelection
            lastSelection = selection
            shift = 0
            echo = nil
            guard animate, let previous, previous != selection else { return }
            do {
                for (step, displacement) in helpGlitchShifts.enumerated() {
                    // 新画面先撕裂两拍，再把上一张反向错位叠回，随脉冲消退。
                    if step == HelpFlashbackTransition.echoStart { echo = previous }
                    shift = displacement
                    try await Task.sleep(for: HelpFlashbackTransition.interval)
                }
                echo = nil
            } catch { return }
        }
    }
}

struct HelpGlitchMessage: View {
    let message: HelpChatMessage
    let fontSize: CGFloat
    let highlights: HelpTextHighlights
    let beat: Int
    let paused: Bool
    @State private var hovering = false

    var body: some View {
        let isRight = message.role == .glitchRight
        let line = message.glitchLine(at: beat, highlights: highlights)
        let delay = isRight ? HelpGlitchTyping.rightDelayMS : HelpGlitchTyping.leftDelayMS
        HelpGlitchPulse(
            delayMilliseconds: message.isGlitchBubble ? delay : 650,
            paused: paused || hovering || !highlights.ranges.isEmpty,
            typingLength: message.isGlitchBubble ? line.text.count : 0
        ) { shift, frame, _ in
            if message.isGlitchBubble {
                let typing = frame.map { HelpGlitchTyping(frame: $0, isRight: isRight) }
                bubble(line: line, isRight: isRight, offset: isRight ? -shift : shift, typing: typing)
            } else {
                HelpGlitchBroadcast(
                    source: message.text, font: .systemFont(ofSize: fontSize, weight: .semibold),
                    highlights: highlights, offset: shift
                )
                .onHover { hovering = $0 }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .id(beat) // 换句才重新打字，悬停后恢复时保留当前句。
    }

    private func bubble(
        line: (text: String, highlights: HelpTextHighlights), isRight: Bool, offset: CGFloat, typing: HelpGlitchTyping?
    ) -> some View {
        let text = HelpMarkdownText(
            source: line.text, font: .monospacedSystemFont(ofSize: fontSize + 3, weight: .bold),
            color: NSColor(white: 0.98, alpha: 1), reportsIdealWidth: true,
            highlights: line.highlights, isLiteral: true, glitchShift: offset, glitchTyping: typing
        )
        return ViewThatFits(in: .horizontal) {
            text.fixedSize()
            text
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 13)
        .background {
            Canvas { context, size in
                let cyan = Color(nsColor: HelpGlitchBroadcast.cyan)
                let pink = Color(nsColor: HelpGlitchBroadcast.pink)
                let edge = isRight ? pink : cyan
                let echo = isRight ? cyan : pink
                let w = size.width - 4, h = size.height - 4
                var outline = Path()
                outline.addLines([
                    CGPoint(x: 11, y: 2), CGPoint(x: w - 10, y: 2), CGPoint(x: w, y: 12),
                    CGPoint(x: w, y: h), CGPoint(x: 3, y: h), CGPoint(x: 11, y: h - 9)
                ])
                outline.closeSubpath()
                context.stroke(outline.offsetBy(dx: 2 + offset / 3, dy: 2), with: .color(echo), lineWidth: 1.5)
                context.fill(outline, with: .color(Color(nsColor: HelpGlitchBroadcast.panel)))
                context.stroke(outline, with: .color(edge), lineWidth: 1.5)
                context.clip(to: outline)
                for y in stride(from: CGFloat(5), to: h, by: 4) {
                    context.fill(Path(CGRect(x: 0, y: y, width: w, height: 1)), with: .color(edge.opacity(0.10)))
                }
                for i in 0..<3 {
                    let x = 16 + CGFloat(i) * 6 + offset / 2
                    context.fill(Path(CGRect(x: x, y: 2, width: 3, height: 5)), with: .color(HelpCalloutKind.radio.tint))
                }
                context.fill(Path(CGRect(x: w - 32 + offset, y: h - 4, width: 24, height: 3)), with: .color(edge))
            }
            .scaleEffect(x: isRight ? -1 : 1, y: 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// 每个词是一条独立色轨。沿用插图的撕裂序列，倒带重播同一拍时也重现同一组颜色。
struct HelpGlitchKeywords: View {
    let source: String
    let fontSize: CGFloat
    let highlights: HelpTextHighlights
    @Environment(\.isDialogBackgroundLocked) private var locked
    @State private var hovering = false

    private static let yellow = NSColor(srgbRed: 1, green: 0.91, blue: 0.26, alpha: 1)
    // 十个词按各译本的相同顺序配色，第八个词与章节标题共用粉色。
    private static let palette = [
        HelpGlitchBroadcast.cyan,
        NSColor(srgbRed: 0.28, green: 0.81, blue: 1, alpha: 1),
        NSColor(srgbRed: 0.44, green: 0.7, blue: 1, alpha: 1),
        NSColor(srgbRed: 0.75, green: 0.58, blue: 1, alpha: 1),
        HelpGlitchBroadcast.pink,
        NSColor(srgbRed: 1, green: 0.42, blue: 0.64, alpha: 1),
        yellow, HelpGlitchBroadcast.pink,
        NSColor(srgbRed: 1, green: 0.59, blue: 0.32, alpha: 1),
        NSColor(srgbRed: 1, green: 0.32, blue: 0.37, alpha: 1)
    ]

    static func colors(in text: String, shift: CGFloat) -> [NSRange: NSColor] {
        // 各译本用逗号、顿号或破折号断拍。保留末尾的三连呼喊，不改原文和 UTF-16 坐标。
        let phrases = text.split { "，、,—–.".contains($0) }
        var colors: [NSRange: NSColor] = [:]
        for (index, phrase) in phrases.enumerated() {
            let range = NSRange(phrase.startIndex..<phrase.endIndex, in: text)
            let flash = shift != 0 && (index + Int(abs(shift))).isMultiple(of: 3)
            let pulse = shift < 0 ? HelpGlitchBroadcast.cyan : yellow
            colors[range] = flash ? pulse : palette[index % palette.count]
        }
        return colors
    }

    var body: some View {
        let searching = !highlights.ranges.isEmpty
        HelpGlitchPulse(delayMilliseconds: 230, paused: hovering || locked || searching) { shift, _, _ in
            HelpGlitchBroadcast(
                source: source, font: .monospacedSystemFont(ofSize: fontSize + 2, weight: .bold),
                highlights: highlights, offset: shift,
                keywordColors: searching ? [:] : Self.colors(in: source, shift: shift)
            )
        }
        .onHover { hovering = $0 }
    }
}

struct HelpGlitchBroadcast: View {
    fileprivate let source: String
    fileprivate let font: NSFont
    fileprivate let highlights: HelpTextHighlights
    fileprivate let offset: CGFloat
    fileprivate var keywordColors: [NSRange: NSColor]? = nil

    nonisolated static let panel = NSColor(srgbRed: 0.045, green: 0.05, blue: 0.105, alpha: 1)
    static let cyan = NSColor(srgbRed: 0.16, green: 0.94, blue: 1, alpha: 1)
    static let pink = NSColor(srgbRed: 1, green: 0.18, blue: 0.52, alpha: 1)

    var body: some View {
        HelpMarkdownText(
            source: source, font: font, color: NSColor(white: 0.96, alpha: 1),
            lineSpacing: 3, alignment: .center, highlights: highlights, isLiteral: keywordColors != nil,
            glitchShift: offset, foregroundColors: keywordColors ?? [:]
        )
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .background(Color(nsColor: Self.panel))
        .overlay {
            Canvas { context, size in
                let cyan = Color(nsColor: Self.cyan)
                let pink = Color(nsColor: Self.pink)
                let yellow = HelpCalloutKind.radio.tint
                func bar(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: Color) {
                    context.fill(Path(CGRect(x: x, y: y, width: width, height: height)), with: .color(color))
                }
                bar(0, 0, 3, size.height, cyan)
                bar(3, 0, 32, 2, yellow)
                bar(size.width - 3, 0, 3, size.height, pink)
                bar(size.width - 35, size.height - 2, 32, 2, yellow)
                guard offset != 0 else { return }
                // 彩条与字形使用同一拍，倒带时一起跳回上一帧。
                let x = size.width * (0.5 + offset / 24)
                bar(x - 32, 4, 56, 2, cyan)
                bar(x + 28, 4, 9, 2, pink)
                bar(size.width - x, size.height - 7, 44, 3, pink)
                bar(size.width - x - 18, size.height - 6, 14, 1, yellow)
                bar(0, size.height * 0.35 + offset, 12, 3, pink)
                bar(size.width - 14, size.height * 0.65 - offset, 14, 2, cyan)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .clipped()
    }
}
