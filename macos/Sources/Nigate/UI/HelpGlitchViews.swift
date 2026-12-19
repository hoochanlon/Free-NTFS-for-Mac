import SwiftUI
import AppKit

/// 逐字绘制时始终保留完整的 TextKit 排版，光标和跳动都不参与尺寸计算。
struct HelpGlitchTyping: Equatable {
    let visibleCount: Int
    let isRight: Bool
    static let bounce: [CGFloat] = [-3, 2, -1]

    @MainActor
    func draw(in view: NSTextView, layout: NSLayoutManager, container: NSTextContainer, context: CGContext) {
        let origin = view.textContainerOrigin
        let accent = isRight ? HelpGlitchBroadcast.pink : HelpGlitchBroadcast.cyan
        var start = 0
        for (index, character) in view.string.enumerated() {
            let range = NSRange(location: start, length: character.utf16.count)
            let glyphs = layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            start = NSMaxRange(range)
            if index == visibleCount {
                let cell = layout.boundingRect(forGlyphRange: glyphs, in: container)
                context.setFillColor(accent.cgColor)
                context.fill(CGRect(x: origin.x + cell.minX, y: origin.y + cell.minY + 2,
                                    width: 3, height: max(1, cell.height - 4)))
                break
            }

            // 新字符冲出基线、反弹再归位。相邻字符反向跳，避免整行一起晃。
            let age = visibleCount - index - 1
            let kick = Self.bounce.indices.contains(age) ? Self.bounce[age] : 0
            let dy = index.isMultiple(of: 2) ? kick : -kick
            context.saveGState()
            if dy != 0 {
                context.setShadow(offset: CGSize(width: dy * 0.7, height: 0), blur: 0, color: accent.cgColor)
            }
            layout.drawGlyphs(forGlyphRange: glyphs, at: CGPoint(x: origin.x, y: origin.y + dy))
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
    @ViewBuilder let content: (CGFloat, Int?) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState
    @State private var shift: CGFloat = 0
    @State private var typingStep: Int? = 0

    var body: some View {
        let animate = !reduceMotion && activeState != .inactive && !paused
        content(animate ? shift : 0, animate && typingLength > 0 ? typingStep : nil)
            .task(id: animate) {
                shift = 0
                typingStep = 0
                guard animate else { return }
                let clock = ContinuousClock()
                do {
                    try await Task.sleep(for: .milliseconds(delayMilliseconds))
                    while !Task.isCancelled {
                        // 打字占用原有的静止时间，长短两句和插图保持同一周期。
                        let nextPulse = clock.now + .milliseconds(3520)
                        if typingLength > 0 {
                            let lastStep = typingLength + HelpGlitchTyping.bounce.count - 1
                            for step in 1...lastStep {
                                typingStep = step
                                try await Task.sleep(for: .milliseconds(65))
                            }
                            typingStep = nil
                        }
                        for step in helpGlitchShifts {
                            shift = step
                            try await Task.sleep(for: .milliseconds(65))
                        }
                        try await clock.sleep(until: nextPulse)
                    }
                } catch { return }
            }
    }
}

struct HelpGlitchImage: View {
    let image: NSImage
    let highlighted: Bool

    var body: some View {
        HelpGlitchPulse(delayMilliseconds: 530, paused: highlighted) { shift, _ in
            HelpGlitchFrame(image: image, shift: shift)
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
                        let displacement = shift * size.width / HelpImageLayout.width

                        // 只重绘撕裂带；底图留在原位，横移时边缘也不会露白。
                        func tear(_ top: CGFloat, _ height: CGFloat, _ strength: CGFloat) {
                            let dx = displacement * strength
                            let y = (top + shift * 0.003) * size.height
                            let rect = CGRect(x: 0, y: y, width: size.width, height: max(1, height * size.height))
                            var strip = context
                            strip.clip(to: Path(rect))
                            strip.draw(original, in: bounds.offsetBy(dx: dx, dy: 0))
                            strip.blendMode = .screen
                            strip.opacity = Double(abs(shift)) * 0.05
                            strip.addFilter(.colorMultiply(dx > 0 ? cyan : pink))
                            strip.draw(original, in: bounds.offsetBy(dx: -dx * 0.5, dy: 0))
                        }

                        tear(0.18, 0.012, -1.1)
                        tear(0.34, 0.065, 1.8)
                        tear(0.41, 0.016, -2.4)
                        tear(0.56, 0.042, -1.5)
                        tear(0.73, 0.009, 2.1)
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
                        .opacity(ghost ? Double(abs(shift)) * 0.055 : (selected ? 1 : 0))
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
                    if step == 2 { echo = previous }
                    shift = displacement
                    try await Task.sleep(for: .milliseconds(65))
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
    @State private var hovering = false

    var body: some View {
        let isRight = message.role == .glitchRight
        let delay = message.isGlitchBubble ? (isRight ? 410 : 160) : 650
        HelpGlitchPulse(
            delayMilliseconds: delay, paused: hovering || !highlights.ranges.isEmpty,
            typingLength: message.isGlitchBubble ? message.text.count : 0
        ) { shift, step in
            if message.isGlitchBubble {
                let typing = step.map { HelpGlitchTyping(visibleCount: $0, isRight: isRight) }
                bubble(isRight: isRight, offset: isRight ? -shift : shift, typing: typing)
            } else {
                HelpGlitchBroadcast(
                    source: message.text, font: .systemFont(ofSize: fontSize, weight: .semibold),
                    highlights: highlights, offset: shift
                )
            }
        }
        .onHover { hovering = $0 }
        .frame(maxWidth: .infinity, alignment: isRight ? .trailing : .leading)
    }

    private func bubble(isRight: Bool, offset: CGFloat, typing: HelpGlitchTyping?) -> some View {
        let text = HelpMarkdownText(
            source: message.text, font: .monospacedSystemFont(ofSize: fontSize + 3, weight: .bold),
            color: NSColor(white: 0.98, alpha: 1), reportsIdealWidth: true,
            highlights: highlights, isLiteral: true, glitchShift: offset, glitchTyping: typing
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

struct HelpGlitchBroadcast: View {
    fileprivate let source: String
    fileprivate let font: NSFont
    fileprivate let highlights: HelpTextHighlights
    fileprivate let offset: CGFloat

    static let panel = NSColor(srgbRed: 0.045, green: 0.05, blue: 0.105, alpha: 1)
    static let cyan = NSColor(srgbRed: 0.16, green: 0.94, blue: 1, alpha: 1)
    static let pink = NSColor(srgbRed: 1, green: 0.18, blue: 0.52, alpha: 1)

    var body: some View {
        HelpMarkdownText(
            source: source, font: font, color: NSColor(white: 0.96, alpha: 1),
            lineSpacing: 3, alignment: .center, highlights: highlights, glitchShift: offset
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
