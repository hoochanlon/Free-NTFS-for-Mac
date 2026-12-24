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

private let helpGlitchShifts: [CGFloat] = [3, -6, 8, -6, 8, 2, -1, 0]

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

struct HelpGlitchImage: View {
    let image: NSImage
    let highlighted: Bool

    var body: some View {
        HelpGlitchPulse(delayMilliseconds: 530, paused: highlighted) { shift, _, _ in
            HelpGlitchFrame(image: image, shift: shift)
        }
    }
}

/// 轮播图与双行片名共用换片节奏和撕裂带，分别用 SwiftUI 与 TextKit 绘制。
private enum HelpFlashbackTransition {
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

/// 精神病插图和闪回轮播共用撕裂带与青、粉色通道偏移。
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
        .aspectRatio(2, contentMode: .fit)
        .frame(maxWidth: HelpImageLayout.width)
        .clipShape(RoundedRectangle(cornerRadius: 8))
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

/// 剧照前的片名。始终保留同一个可选的文本视图，静止和破碎期间占用相同的行高。
struct HelpShatterTitle: View {
    let source: String
    let fontSize: CGFloat
    let highlights: HelpTextHighlights
    let intro: HelpShatterIntro?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.isDialogBackgroundLocked) private var locked
    @State private var frame: HelpShatterFrame?

    private var firstFrame: HelpShatterFrame {
        guard let intro else { return .still }
        return HelpShatterFrame(progress: 0, phase: .intro(intro))
    }

    static func font(for bodySize: CGFloat, language: AppLanguage) -> NSFont {
        // 日文标题比中文长，给闪回时的放大和横向错位留出空间。
        let (increase, weight): (CGFloat, NSFont.Weight) = switch language {
        case .zhCN, .zhTW: (26, .medium)
        case .ja: (16, .heavy)
        default: (13, .heavy)
        }
        return .systemFont(ofSize: bodySize + increase, weight: weight)
    }

    var body: some View {
        let animate = !reduceMotion && activeState != .inactive && !locked && highlights.ranges.isEmpty
        let current = animate ? (frame ?? firstFrame) : .still
        let glowX = 0.5 + current.flashback.shift * 0.012
        HelpMarkdownText(
            source: source, font: Self.font(for: fontSize, language: L10n.language), color: HelpShatterFrame.blood,
            lineSpacing: 3, alignment: .center, highlights: highlights, shatter: current
        )
        .background {
            EllipticalGradient(colors: [Color(red: 0.16, green: 0.012, blue: 0.019),
                                        Color(red: 0.042, green: 0.006, blue: 0.012)],
                               center: UnitPoint(x: glowX, y: 0.5), endRadiusFraction: 0.7)
        }
        .frame(maxWidth: HelpImageLayout.width)
        .frame(maxWidth: .infinity)
        .task(id: animate ? source : nil) {
            frame = nil
            guard animate else { return }
            let clock = ContinuousClock()
            let beat = HelpGlitchPlayback.interval
            let ticks = 108
            do {
                while !Task.isCancelled {
                    let opening = clock.now
                    var start = opening
                    if let intro {
                        typealias Timing = HelpShatterFrame.IntroTiming
                        for tick in 0..<Timing.total where Timing.needsFrame(at: tick) {
                            try await clock.sleep(until: opening + Timing.offset(at: tick))
                            frame = HelpShatterFrame(progress: Timing.progress(at: tick), phase: .intro(intro))
                        }
                        start = opening + Timing.offset(at: Timing.total)
                    }
                    let impact = start + beat / 3
                    // 完整片名蓄力 600 ms 后撞击。重聚后静止 300 ms，再从头播放。
                    let leadTicks = 18
                    for tick in 0..<leadTicks {
                        try await clock.sleep(until: start + (impact - start) * tick / leadTicks)
                        frame = HelpShatterFrame(progress: CGFloat(tick + 1) / CGFloat(leadTicks), phase: .tension)
                    }
                    // 撞击后的前 300 ms 以 60 fps 捕捉爆裂，余下的残影用 30 fps。
                    for tick in 0..<ticks where tick <= 18 || tick.isMultiple(of: 2) {
                        try await clock.sleep(until: impact + beat * tick / ticks)
                        frame = HelpShatterFrame(progress: CGFloat(tick) / CGFloat(ticks))
                    }
                    try await clock.sleep(until: impact + beat)
                    frame = .still
                    try await clock.sleep(until: start + beat * 3 / 2)
                }
            } catch { return }
        }
    }
}

/// 时间轴只驱动绘制，不改动 TextKit 字形、选区或换行。
struct HelpShatterFrame: Equatable {
    enum Phase: Equatable { case still, intro(HelpShatterIntro), tension, burst }

    /// 前奏独立按 60 fps 计时，放慢读词不影响后面整句的爆裂和闪回。
    enum IntroTiming {
        static let word = 54                 // 「巨献」「梦想」各 900 ms
        static let tremor = word + word / 2  // 「梦想」先静止半拍，再逐渐失稳
        static let crack = word * 2
        static let impact = crack + 72       // 「破灭的」用 1.2 s 逐渐开裂
        static let stack = impact + 15       // 爆裂 250 ms
        static let assemble = stack + 72     // 双行特写 1.2 s
        static let total = assemble + 18     // 合句 300 ms

        static func offset(at tick: Int) -> Duration { .seconds(1) * tick / 60 }
        static func progress(at tick: Int) -> CGFloat { CGFloat(tick) / CGFloat(total) }

        // 将轮播每 65 ms 一拍的换片脉冲对齐到前奏帧，不单独启动计时器。
        static func flashbackStep(at tick: Int) -> Int {
            let elapsed = offset(at: max(0, tick - stack))
            return min(Int(elapsed / HelpFlashbackTransition.interval), helpGlitchShifts.count - 1)
        }

        static func needsFrame(at tick: Int) -> Bool {
            if tick < tremor { return tick <= 8 || tick == word }
            if tick <= stack + 8 || tick >= assemble { return true }
            // 双行文字停稳后，裂口仍以 30 fps 颤动；换片脉冲也要准时换拍。
            return (tick - stack).isMultiple(of: 2) || flashbackStep(at: tick) != flashbackStep(at: tick - 1)
        }
    }

    static let blood = NSColor(srgbRed: 1, green: 0.105, blue: 0.125, alpha: 1)
    private static let crimson = NSColor(srgbRed: 0.68, green: 0, blue: 0.065, alpha: 1)
    private static let rim = NSColor(srgbRed: 1, green: 0.29, blue: 0.25, alpha: 1)
    private static let glint = NSColor(srgbRed: 1, green: 0.69, blue: 0.61, alpha: 1)

    // 为双行片名预留固定高度，整句归位时不移动下面的剧照。
    static let inset: CGFloat = 30
    static let still = Self(progress: 0, phase: .still)
    let progress: CGFloat
    var phase: Phase = .burst

    // 背景底光和 TextKit 画面只在双行入场时共用同一个换片脉冲。
    fileprivate var flashback: (shift: CGFloat, echo: CGFloat) {
        guard case .intro = phase, progress >= IntroTiming.progress(at: IntroTiming.stack),
              progress < IntroTiming.progress(at: IntroTiming.assemble) else { return (0, 0) }
        let step = IntroTiming.flashbackStep(at: Int((progress * CGFloat(IntroTiming.total)).rounded()))
        let shift = helpGlitchShifts[step]
        return (shift, step >= HelpFlashbackTransition.echoStart ? HelpFlashbackTransition.echoOpacity(shift) : 0)
    }

    private func ramp(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
        let t = min(1, max(0, (progress - start) / (end - start)))
        return t * t * (3 - 2 * t)
    }

    // 同一块玻璃的切口、转向和粒子轨迹在各帧之间保持不变。
    private func noise(_ seed: Int) -> CGFloat {
        let n = sin(CGFloat(seed + 1) * 12.9898) * 43758.5453
        return n - floor(n)
    }

    /// 整幅面板共用一块玻璃。主裂口既是闪回时两半字形的切线，也是最后留下的亮边。
    private struct Fracture {
        let seam: [CGPoint]
        let facets: CGPath
        let edges: CGPath
        let glints: CGPath

        // nil 为整句闪回的切线；双行裂口从第三拍的静止形状（0 秒）开始失稳。
        init(in bounds: CGRect, stackedAt seconds: CGFloat? = nil) {
            let faces = CGMutablePath()
            let lines = CGMutablePath()
            let sparks = CGMutablePath()
            glints = sparks
            // 以 1000 × 100 构图，第三个数是切面在该处的厚度（pt），在折角处骤宽再收尖。
            @discardableResult
            func cut(_ vertices: [(CGFloat, CGFloat, CGFloat)]) -> [CGPoint] {
                let joints = vertices.map { x, y, depth -> (point: CGPoint, depth: CGFloat, flash: CGFloat) in
                    var point = CGPoint(x: bounds.minX + bounds.width * x / 1000, y: bounds.minY + bounds.height * y / 100)
                    guard let t = seconds, t > 0 else { return (point, depth, 0) }
                    // 用原坐标决定相位，分叉根部与主缝同步。慢速拉扯中穿插短促的反向弹跳。
                    let pull = sin(23 * t - 0.039 * x + 0.17 * y)
                    let jolt = sin(61 * t + 0.113 * x + 0.31 * y)
                    let snap = jolt * jolt * jolt
                    // 两端始终贴边，字间的振幅减半，避免切掉上下两行的笔画。
                    let gain: CGFloat = (380...630).contains(x) ? 0.5 : 1
                    if x > 0 && x < 1000 { point.x += gain * (1.5 * pull - 1.2 * snap) }
                    point.y += gain * (2.1 * pull + 1.8 * snap)
                    return (point, depth * (1 + 0.38 * snap), max(0, snap - 0.6))
                }
                let upper = joints.map(\.point)
                lines.addLines(between: upper)
                faces.addLines(between: upper)
                for i in upper.indices.reversed() {
                    let joint = joints[i]
                    faces.addLine(to: CGPoint(x: joint.point.x, y: joint.point.y + joint.depth))
                    if i > 0, joint.flash > 0 {
                        let dx = upper[i - 1].x - joint.point.x
                        let dy = upper[i - 1].y - joint.point.y
                        sparks.move(to: joint.point)
                        sparks.addLine(to: CGPoint(x: joint.point.x + dx * joint.flash, y: joint.point.y + dy * joint.flash))
                    }
                }
                faces.closeSubpath()
                return upper
            }
            if seconds != nil {
                // 双行片名中间是狭长的断面，两端翻起，右侧有一条几乎竖直的裂缝。
                seam = cut([
                    (0, 47, 4), (95, 43, 0.3), (108, 44, 1), (116, 38, 4), (134, 35, 5),
                    (213, 43, 2), (268, 49, 0.5), (322, 50, 1), (386, 49, 2), (402, 50, 0),
                    (434, 49, 3.5), (571, 49, 1.4), (622, 49, 0.6), (734, 49, 1), (750, 51, 2), (761, 46, 0),
                    (790, 25, 4), (806, 21, 0), (834, 13, 5), (900, 9, 1), (922, 14, 0.3),
                    (903, 61, 0.2), (940, 65, 3), (1000, 56, 4)
                ])
                cut([(213, 43, 2), (273, 51, 0.3), (337, 62, 0)])
                cut([(268, 49, 0), (253, 28, 0.8), (246, 24, 0)])
                cut([(409, 68, 0), (461, 73, 0.6), (532, 58, 2), (571, 49, 0)])
                cut([(790, 25, 0), (820, 22, 2), (834, 13, 0)])
                facets = faces
                edges = lines
                return
            }
            seam = cut([
                (0, 57, 3), (74, 68, 0.4), (103, 32, 4), (119, 30, 0.5), (169, 10, 2),
                (194, 15, 5), (247, 43, 0), (253, 42, 1), (365, 68, 0.3), (387, 66, 4),
                (395, 71, 1), (524, 51, 0.3), (541, 51, 2), (707, 46, 0.2), (748, 52, 3),
                (762, 51, 0), (840, 16, 4), (867, 19, 1), (925, 59, 0.4), (1000, 32, 3)
            ])
            cut([(74, 68, 1), (110, 72, 3), (141, 92, 0)])
            cut([(247, 43, 0), (278, 29, 1.6), (282, 31, 0), (313, 23, 0)])
            cut([(365, 68, 0), (352, 81, 4), (368, 78, 1), (524, 51, 0)])
            cut([(524, 51, 0.5), (577, 56, 0), (602, 55, 2), (654, 85, 0)])
            cut([(748, 52, 2), (793, 35, 0), (810, 34, 1.5), (840, 16, 0)])
            cut([(925, 59, 0), (904, 77, 3), (898, 75, 0.5), (865, 83, 0)])
            facets = faces
            edges = lines
        }
    }

    private func drawFracture(_ crack: Fracture, opacity: CGFloat, context: CGContext) {
        guard opacity > 0 else { return }
        let impact = phase == .burst ? 1 - ramp(0, 0.09) : 0
        context.saveGState()
        context.setAlpha(opacity)
        context.setLineJoin(.bevel)
        // 暗切口隔开同色的笔画和玻璃；爆裂后固定在原位，不随飞散的字形移动。
        context.addPath(crack.edges)
        context.setLineWidth(3)
        context.setStrokeColor(NSColor.black.withAlphaComponent(0.82).cgColor)
        context.strokePath()
        context.setShadow(offset: .zero, blur: 4 + 6 * impact, color: Self.crimson.cgColor)
        context.addPath(crack.facets)
        context.setFillColor(Self.blood.cgColor)
        context.fillPath()
        context.addPath(crack.edges)
        context.setLineWidth(0.9 + 1.6 * impact)
        context.setStrokeColor(impact > 0.5 ? Self.glint.cgColor : Self.rim.cgColor)
        context.strokePath()
        if !crack.glints.isEmpty {
            // 只让突然张开的局部断面闪亮，避免整条裂缝一起明灭。
            context.addPath(crack.glints)
            context.setLineWidth(1.4)
            context.setStrokeColor(Self.glint.cgColor)
            context.strokePath()
        }
        context.restoreGState()
    }

    /// 单词特写与完整片名共用笔画错位，裂痕由各自的时间轴单独控制。
    @MainActor
    private func drawTension(_ glyphs: NSRange, in rect: CGRect, origin: CGPoint,
                             layout: NSLayoutManager, context: CGContext, progress: CGFloat) {
        // 频率和振幅一起上升，窄带与主体反向抖动，仍能读出整行文字。
        let strain = progress * progress
        let wave = sin(2 * CGFloat.pi * (1.25 * progress + 2.5 * strain))
        let shift = wave * (0.4 + 1.5 * strain)
        let spread = 0.8 + 2.4 * strain
        let cut = (rect.minY + rect.height * (0.46 + 0.12 * wave)).rounded()
        let bottom = cut + (rect.height * 0.16).rounded()
        func band(_ start: CGFloat, _ end: CGFloat, dx: CGFloat) {
            context.saveGState()
            context.clip(to: CGRect(x: rect.minX - 12, y: start, width: rect.width + 24, height: end - start))
            let point = CGPoint(x: origin.x + dx, y: origin.y)
            for sign: CGFloat in [-1, 1] {
                context.setShadow(offset: CGSize(width: sign * spread, height: 0), blur: 0,
                                  color: sign < 0 ? Self.crimson.cgColor : Self.rim.cgColor)
                layout.drawGlyphs(forGlyphRange: glyphs, at: point)
            }
            context.restoreGState()
        }
        band(rect.minY, cut, dx: shift)
        band(cut, bottom, dx: -3 * shift)
        band(bottom, rect.maxY, dx: shift)
    }

    /// 直接搬动排好版的字形。即使译文把同一个词组换到了两行，特写时也将它拼回一行。
    @MainActor
    private func drawIntro(_ intro: HelpShatterIntro, in bounds: CGRect, origin: CGPoint,
                           layout: NSLayoutManager, container: NSTextContainer, context: CGContext) {
        let all = layout.glyphRange(for: container)
        guard progress < 1, let storage = layout.textStorage,
              intro.words.allSatisfy({ NSMaxRange($0) <= storage.length }) else {
            layout.drawGlyphs(forGlyphRange: all, at: origin)
            return
        }
        let words = intro.words.map { layout.glyphRange(forCharacterRange: $0, actualCharacterRange: nil) }
        typealias Timing = IntroTiming
        let at = Timing.progress(at:)
        let join = ramp(at(Timing.assemble), 1)
        // 只取完整爆裂的碎片和粒子段；第三拍结束后直接切到双行字，不闪回。
        let burst: HelpShatterFrame?
        if progress >= at(Timing.impact), progress < at(Timing.stack) {
            let elapsed = (progress - at(Timing.impact)) / (at(Timing.stack) - at(Timing.impact))
            burst = Self(progress: elapsed * 0.58)
        } else {
            burst = nil
        }
        func closeUp(_ glyphs: NSRange, center: CGPoint, height: CGFloat, stretch: CGFloat = 1) {
            var fragments: [(NSRange, CGRect)] = []
            layout.enumerateLineFragments(forGlyphRange: glyphs) { _, _, _, line, _ in
                let part = NSIntersectionRange(glyphs, line)
                let rect = layout.boundingRect(forGlyphRange: part, in: container)
                if !rect.isEmpty { fragments.append((part, rect.offsetBy(dx: origin.x, dy: origin.y))) }
            }
            let width = fragments.reduce(CGFloat.zero) { $0 + $1.1.width }
            guard width > 0, let lineHeight = fragments.map({ $0.1.height }).max() else { return }
            let scale = min(height / lineHeight, bounds.width * 0.88 / (width * stretch))
            var x = center.x - width * scale * stretch / 2
            for (part, rect) in fragments {
                let midX = x + rect.width * scale * stretch / 2
                context.saveGState()
                context.translateBy(x: midX + (rect.midX - midX) * join, y: center.y + (rect.midY - center.y) * join)
                context.scaleBy(x: scale * stretch * (1 - join) + join, y: scale * (1 - join) + join)
                context.translateBy(x: -rect.midX, y: -rect.midY)
                if let burst {
                    burst.drawShards(in: rect, seed: part.location, context: context) {
                        layout.drawGlyphs(forGlyphRange: part, at: origin)
                    }
                } else if glyphs == words[2] {
                    // 双行入场时闪回的是爆炸前已开裂的第三拍，不再重复爆炸。
                    let elapsed = (progress - at(Timing.crack)) / (at(Timing.impact) - at(Timing.crack))
                    drawCrackingText(in: rect, seed: part.location, amount: min(1, elapsed), context: context) {
                        layout.drawGlyphs(forGlyphRange: part, at: origin)
                    }
                } else if progress >= at(Timing.tremor), progress < at(Timing.crack) {
                    // 特写已经放大了笔画，只取整句蓄力的前八成，不提前画裂痕。
                    let elapsed = (progress - at(Timing.tremor)) / (at(Timing.crack) - at(Timing.tremor))
                    drawTension(part, in: rect, origin: origin, layout: layout, context: context, progress: elapsed * 0.8)
                } else {
                    layout.drawGlyphs(forGlyphRange: part, at: origin)
                }
                context.restoreGState()
                x += rect.width * scale * stretch
            }
        }

        // 每个词留出完整的阅读时间，爆裂不占用第三拍的停留时间。
        if progress < at(Timing.stack) {
            let index = progress < at(Timing.word) ? 0 : (progress < at(Timing.crack) ? 1 : 2)
            let start = index * Timing.word
            let kick = index == 1 ? 0 : 1 - ramp(at(start), at(start + 8))
            closeUp(words[index], center: CGPoint(x: bounds.midX, y: bounds.midY),
                    height: bounds.height * (0.78 + 0.16 * kick))
            if index == 2 {
                // 「破灭的」首帧即有切口，撞击瞬间闪亮，切到「泡影／之城」后裂口开始颤动。
                let opacity = 0.65 + 0.35 * ramp(at(Timing.crack), at(Timing.impact))
                (burst ?? self).drawFracture(Fracture(in: bounds, stackedAt: 0), opacity: opacity, context: context)
            }
            return
        }

        // 上下两半从相反方向咬合，错开少许，留出中间的血红切口。
        let slide = 1 - ramp(at(Timing.stack), at(Timing.stack + 8))
        let offset = min(bounds.width * 0.06, bounds.height * (0.05 + 0.11 * slide))
        let (shift, echoOpacity) = flashback
        let elapsed = (progress - at(Timing.stack)) * CGFloat(Timing.total) / 60
        let glass = Fracture(in: bounds, stackedAt: elapsed)
        HelpFlashbackTransition.drawLayer(in: bounds, shift: shift, context: context) {
            for index in 3...4 {
                let side: CGFloat = index == 3 ? -1 : 1
                let center = CGPoint(x: bounds.midX + side * offset, y: bounds.midY + side * bounds.height * 0.25)
                closeUp(words[index], center: center, height: bounds.height * 0.5, stretch: 1.28)
            }
            drawFracture(glass, opacity: 1 - join, context: context)
        }
        if echoOpacity > 0 {
            context.saveGState()
            context.clip(to: bounds)
            context.setAlpha(echoOpacity)
            context.translateBy(x: -shift, y: 0)
            HelpFlashbackTransition.drawLayer(in: bounds, shift: -shift, context: context, isEcho: true) {
                closeUp(words[2], center: CGPoint(x: bounds.midX, y: bounds.midY), height: bounds.height * 0.78)
            }
            context.restoreGState()
        }
        guard join > 0 else { return }

        // 最后 300 ms：双行片名缩回句内，前三拍的字形依次从上下两侧归位。
        for (index, word) in words.prefix(3).enumerated() {
            let start = Timing.assemble + 2 + index * 3
            let arrival = ramp(at(start), at(start + 10))
            let dy = (index == 1 ? 1 : -1) * bounds.height * 0.32 * (1 - arrival)
            context.saveGState()
            context.setAlpha(arrival)
            layout.drawGlyphs(forGlyphRange: word, at: CGPoint(x: origin.x, y: origin.y + dy))
            context.restoreGState()
        }
        // 补齐未分入特写的连接词和标点，不重复绘制已归位的字形。
        context.saveGState()
        context.setAlpha(ramp(at(Timing.total - 6), 1))
        var cursor = all.location
        for word in words.sorted(by: { $0.location < $1.location }) {
            if word.location > cursor {
                layout.drawGlyphs(forGlyphRange: NSRange(location: cursor, length: word.location - cursor), at: origin)
            }
            cursor = NSMaxRange(word)
        }
        if cursor < NSMaxRange(all) {
            layout.drawGlyphs(forGlyphRange: NSRange(location: cursor, length: NSMaxRange(all) - cursor), at: origin)
        }
        context.restoreGState()
    }

    @MainActor
    func draw(in bounds: CGRect, origin: CGPoint, layout: NSLayoutManager, container: NSTextContainer, context: CGContext) {
        if case let .intro(intro) = phase {
            drawIntro(intro, in: bounds, origin: origin, layout: layout, container: container, context: context)
            return
        }
        let darkEdge = Self.crimson.cgColor
        let brightEdge = Self.rim.cgColor
        let all = layout.glyphRange(for: container)
        if phase == .still || (phase == .burst && progress >= 1) {
            layout.drawGlyphs(forGlyphRange: all, at: origin)
            return
        }
        let crack = Fracture(in: bounds)
        let crackOpacity = phase == .tension ? 0.5 * ramp(0.6, 1) : 1 - ramp(0.91, 1)
        defer { drawFracture(crack, opacity: crackOpacity, context: context) }
        if phase == .burst && progress >= 0.58 {
            // 先空出约 230 ms，只留裂痕。标题放大闪回四帧，再切回同一块空玻璃。
            let split: CGFloat
            switch progress {
            case 0.70..<0.74: split = 1
            case 0.74..<0.77: split = -0.6
            case 0.9...: split = 0.38 * (1 - ramp(0.9, 1))
            default: return
            }
            // 整句接近满宽时，横向错位和放大共用两侧留白，纵向仍保留闪回的冲击。
            let halfWidth = layout.usedRect(for: container).width / 2
            let margin = max(0, bounds.width / 2 - halfWidth - 2)
            let shift = min(14, margin / 2)
            let zoomX = 1 + min(0.2, (margin - shift) / max(1, halfWidth)) * abs(split)
            let zoomY = 1 + 0.2 * abs(split)
            for sign: CGFloat in [-1, 1] {
                context.saveGState()
                // 先固定切口，再让两块玻璃中的字形朝相反方向跳动。
                let edge = sign < 0 ? bounds.minY : bounds.maxY
                context.beginPath()
                context.addLines(between: crack.seam)
                context.addLine(to: CGPoint(x: bounds.maxX, y: edge))
                context.addLine(to: CGPoint(x: bounds.minX, y: edge))
                context.closePath()
                context.clip()
                context.translateBy(x: bounds.midX + sign * split * shift, y: bounds.midY + sign * abs(split) * 3)
                context.scaleBy(x: zoomX, y: zoomY)
                context.translateBy(x: -bounds.midX, y: -bounds.midY)
                layout.drawGlyphs(forGlyphRange: all, at: origin)
                context.restoreGState()
            }
            return
        }
        layout.enumerateLineFragments(forGlyphRange: all) { _, used, _, glyphs, _ in
            guard !used.isEmpty else { return }
            let rect = used.offsetBy(dx: origin.x, dy: origin.y)
            if phase == .tension {
                drawTension(glyphs, in: rect, origin: origin, layout: layout, context: context, progress: progress)
                return
            }
            // 碎片散去前，最后两道血色残影朝相反方向拉开。
            let echo = ramp(0, 0.04) * (1 - ramp(0.14, 0.42))
            let spread = 1 + ramp(0, 0.16) * 8 + ramp(0.16, 0.42) * 7
            for sign: CGFloat in [-1, 1] where echo > 0 {
                context.saveGState()
                context.setAlpha(0.18 * echo)
                context.setShadow(offset: CGSize(width: sign * 2, height: 0), blur: spread / 5,
                                  color: sign < 0 ? darkEdge : brightEdge)
                let point = CGPoint(x: origin.x + sign * spread, y: origin.y - sign * spread / 4)
                layout.drawGlyphs(forGlyphRange: glyphs, at: point)
                context.restoreGState()
            }
            drawShards(in: rect, seed: glyphs.location, context: context) {
                layout.drawGlyphs(forGlyphRange: glyphs, at: origin)
            }
        }
    }

    // 相邻玻璃共用倾斜的边。开裂和炸开使用同一批撞击点，切口不会在爆裂时换位置。
    private func forEachGlassCell(in rect: CGRect, seed: Int, _ visit: (Int, [CGPoint], CGPoint) -> Void) {
        let count = max(1, Int((rect.width / (rect.height * 0.72)).rounded()))
        let width = rect.width / CGFloat(count)
        func edge(_ index: Int, top: Bool) -> CGPoint {
            let jitter = (index == 0 || index == count) ? 0 : noise(seed + index * 2 + (top ? 0 : 1)) - 0.5
            return CGPoint(x: rect.minX + (CGFloat(index) + jitter * 0.6) * width,
                           y: top ? rect.minY : rect.maxY)
        }
        for column in 0..<count {
            let corners = [edge(column, top: true), edge(column + 1, top: true),
                           edge(column + 1, top: false), edge(column, top: false)]
            let impact = CGPoint(x: rect.minX + width * (CGFloat(column) + 0.5),
                                 y: rect.minY + rect.height * (0.24 + 0.52 * noise(seed + column)))
            visit(column, corners, impact)
        }
    }

    @MainActor
    private func drawCrackingText(in rect: CGRect, seed: Int, amount: CGFloat, context: CGContext, drawText: () -> Void) {
        let cuts = CGMutablePath()
        func extend(from a: CGPoint, to b: CGPoint, startingAt delay: CGFloat) {
            let length = min(1, (amount - delay) / 0.4)
            guard length > 0 else { return }
            cuts.move(to: a)
            cuts.addLine(to: CGPoint(x: a.x + (b.x - a.x) * length, y: a.y + (b.y - a.y) * length))
        }
        forEachGlassCell(in: rect, seed: seed) { column, corners, impact in
            // 从中间往两侧传递，每个撞击点先裂出一条细缝，再向四角分叉。
            let onset = abs(impact.x - rect.midX) / rect.width * 0.9 - 0.22
            for (side, corner) in corners.enumerated() {
                let delay = onset + CGFloat(side) * 0.105 + noise(seed + column * 4 + side) * 0.055
                extend(from: impact, to: corner, startingAt: delay)
            }
            if column > 0 {
                // 临近爆裂，沿相邻碎片共用的边把裂口连起来。
                extend(from: corners[0], to: corners[3], startingAt: 0.45 + noise(seed + column) * 0.15)
            }
        }

        // 在独立字形层内切掉笔画，留下两侧的反光，不擦除下方背景。
        let gap = rect.height * (0.009 + 0.029 * amount * amount)
        context.beginTransparencyLayer(in: rect, auxiliaryInfo: nil)
        drawText()
        context.saveGState()
        context.setBlendMode(.sourceAtop)
        context.setStrokeColor(Self.glint.withAlphaComponent(0.55).cgColor)
        context.setLineWidth(gap + rect.height * 0.016)
        context.addPath(cuts)
        context.strokePath()
        context.setBlendMode(.clear)
        context.setLineWidth(gap)
        context.addPath(cuts)
        context.strokePath()
        context.restoreGState()
        context.endTransparencyLayer()
    }

    @MainActor
    private func drawShards(in rect: CGRect, seed: Int, context: CGContext, drawText: () -> Void) {
        // 撞击瞬间断面反白，随后只保留碎片边缘的反光。
        let flash = 1 - ramp(0.01, 0.065)
        forEachGlassCell(in: rect, seed: seed) { column, corners, impact in
            for side in corners.indices {
                let a = corners[side], b = corners[(side + 1) % 4]
                let center = CGPoint(x: (a.x + b.x + impact.x) / 3, y: (a.y + b.y + impact.y) / 3)
                let id = (seed + column * 4 + side) * 13
                let distance = (center.x - rect.midX) / rect.width
                // 冲击从行中心传到两端只用一帧。起速最高，约 100 ms 飞完一半行程。
                let age = max(0, progress - abs(distance) * 0.018)
                let flight = 1 - exp(-16 * age)
                let lifetime = 0.32 + noise(id) * 0.10
                let opacity = 1 - ramp(lifetime - 0.21, lifetime)
                let dx = (distance * 142 + (noise(id + 1) - 0.5) * 56) * flight
                let lift = (center.y - rect.midY) * 1.7 + (noise(id + 2) - 0.5) * 27
                let dy = lift * flight + 58 * age * age
                let tint = noise(id + 3) < 0.5 ? Self.blood : Self.rim
                if opacity > 0 {
                    let spin = (noise(id + 4) - 0.5) * (2.4 * flight + 13 * age)
                    let face = abs(cos(spin))
                    context.saveGState()
                    context.translateBy(x: center.x + dx, y: center.y + dy)
                    context.rotate(by: spin)
                    context.scaleBy(x: 0.15 + 0.85 * face, y: 1)
                    context.translateBy(x: -center.x, y: -center.y)
                    context.beginPath()
                    context.addLines(between: [a, impact, b])
                    context.closePath()
                    context.clip()
                    context.setAlpha(opacity)
                    drawText()
                    // 翻到侧面时反光增强，撞击瞬间切口发亮，随后只剩血红色的棱边。
                    let glint = 1 - face
                    context.setFillColor(tint.withAlphaComponent(0.10 + 0.3 * glint).cgColor)
                    context.fill(rect)
                    context.setStrokeColor(tint.cgColor)
                    context.setLineWidth(1.3 + flash * 2)
                    context.strokeLineSegments(between: [a, impact, impact, b])
                    context.setAlpha(opacity * max(flash, glint))
                    context.setStrokeColor(Self.glint.cgColor)
                    context.setLineWidth(1 + flash)
                    context.strokeLineSegments(between: [a, impact, impact, b])
                    context.restoreGState()
                }

                // 碎片在消融时分裂为离散光点，每个光点只在格点间跃迁。
                let dust = ramp(lifetime - 0.17, lifetime - 0.06) * (1 - ramp(lifetime, lifetime + 0.16))
                guard dust > 0 else { continue }
                context.saveGState()
                context.setFillColor(tint.cgColor)
                for i in 0..<3 {
                    let key = id + 5 + 2 * i
                    let x = center.x + dx + (noise(key) - 0.5) * 42 * flight
                    let y = center.y + dy + (noise(key + 1) - 0.5) * 24 * flight
                    let size = 1 + noise(key) * 1.5
                    context.setAlpha(dust * (0.55 + 0.45 * sin(progress * 55 + CGFloat(key))))
                    context.fill(CGRect(x: (x / 2).rounded() * 2, y: (y / 2).rounded() * 2,
                                        width: size, height: size))
                }
                context.restoreGState()
            }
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
    private static let palette = [
        HelpGlitchBroadcast.cyan,
        NSColor(srgbRed: 0.44, green: 0.7, blue: 1, alpha: 1),
        NSColor(srgbRed: 0.75, green: 0.58, blue: 1, alpha: 1),
        HelpGlitchBroadcast.pink, yellow, HelpGlitchBroadcast.pink,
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
