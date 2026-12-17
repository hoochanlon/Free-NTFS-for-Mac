import SwiftUI
import AppKit

/// 气泡、插图和广播依次撕裂，静止期间不逐帧刷新。
private struct HelpGlitchPulse<Content: View>: View {
    let delayMilliseconds: Int
    let paused: Bool
    @ViewBuilder let content: (CGFloat) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState
    @State private var shift: CGFloat = 0

    var body: some View {
        let animate = !reduceMotion && activeState != .inactive && !paused
        content(animate ? shift : 0)
            .task(id: animate) {
                shift = 0
                guard animate else { return }
                do {
                    try await Task.sleep(for: .milliseconds(delayMilliseconds))
                    while !Task.isCancelled {
                        for step: CGFloat in [3, -6, 8, -6, 8, 2, -1, 0] {
                            shift = step
                            try await Task.sleep(for: .milliseconds(65))
                        }
                        try await Task.sleep(for: .seconds(3))
                    }
                } catch { return }
            }
    }
}

struct HelpGlitchImage: View {
    let image: NSImage
    let highlighted: Bool

    var body: some View {
        let source = Image(nsImage: image).interpolation(.high)
        let cyan = Color(nsColor: HelpGlitchBroadcast.cyan)
        let pink = Color(nsColor: HelpGlitchBroadcast.pink)
        HelpGlitchPulse(delayMilliseconds: 530, paused: highlighted) { shift in
            source.resizable().overlay {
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
}

struct HelpGlitchMessage: View {
    let message: HelpChatMessage
    let fontSize: CGFloat
    let highlights: HelpTextHighlights
    @State private var hovering = false

    var body: some View {
        let isRight = message.role == .glitchRight
        let delay = message.isGlitchBubble ? (isRight ? 410 : 160) : 650
        HelpGlitchPulse(delayMilliseconds: delay, paused: hovering || !highlights.ranges.isEmpty) { shift in
            if message.isGlitchBubble {
                bubble(isRight: isRight, offset: isRight ? -shift : shift)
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

    private func bubble(isRight: Bool, offset: CGFloat) -> some View {
        let text = HelpMarkdownText(
            source: message.text, font: .monospacedSystemFont(ofSize: fontSize + 3, weight: .bold),
            color: NSColor(white: 0.98, alpha: 1), reportsIdealWidth: true,
            highlights: highlights, isLiteral: true, glitchShift: offset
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
