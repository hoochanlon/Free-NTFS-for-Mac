import SwiftUI

struct HelpBlackwallCard: View {
    let paragraphs: [String]
    let blockID: Int
    let font: NSFont
    let highlights: (HelpTextPart) -> HelpTextHighlights

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(paragraphs.indices, id: \.self) { index in
                let part = HelpTextPart.item(index)
                HelpMarkdownText(
                    source: paragraphs[index], font: font, color: NSColor(white: 0.94, alpha: 1),
                    lineSpacing: 5, alignment: .natural, highlights: highlights(part)
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(HelpScrollTarget.fragment(blockID, part))
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 19)
        .background {
            BlackwallSurface()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .environment(\.colorScheme, .dark)
    }
}

private struct BlackwallSurface: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState
    @State private var isVisible = false

    private let panel = HelpCutCornerPanel(cut: 16)
    private let scarlet = Color(red: 1, green: 0.12, blue: 0.19)

    var body: some View {
        let animate = isVisible && !reduceMotion && activeState != .inactive
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.22, green: 0.02, blue: 0.05), Color(white: 0.04),
                         Color(red: 0.035, green: 0.035, blue: 0.055), Color(red: 0.18, green: 0.015, blue: 0.045)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            texture
            panel.stroke(scarlet.opacity(0.55), lineWidth: 2)
            // 只让破碎的边线缓慢明灭，静态纹理和 TextKit 正文不参与动画。
            let edge = panel.stroke(scarlet, style: StrokeStyle(lineWidth: 5, dash: [56, 5, 9, 3, 3, 94, 21, 166]))
                .shadow(color: scarlet, radius: 5)
            if animate {
                edge.phaseAnimator([false, true]) { line, bright in
                    line.opacity(bright ? 1 : 0.48)
                } animation: { _ in .easeInOut(duration: 2.6) }
            } else {
                edge.opacity(0.75)
            }
        }
        .clipShape(panel)
        .onGeometryChange(for: Bool.self) { proxy in
            guard let viewport = proxy.bounds(of: .scrollView) else { return true }
            return viewport.intersects(CGRect(origin: .zero, size: proxy.size))
        } action: { isVisible = $0 }
    }

    private var texture: some View {
        Canvas { context, size in
            var lines = Path()
            for y in stride(from: CGFloat(0), to: size.height, by: 4) {
                lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
            }
            context.fill(lines, with: .color(scarlet.opacity(0.045)))

            // 从两侧向内分叉，裂纹穿过文字边界后迅速淡出。坐标固定，滚动时不重抽噪点。
            for right in [false, true] {
                var edge = context
                if right {
                    edge.translateBy(x: size.width, y: 0)
                    edge.scaleBy(x: -1, y: 1)
                }
                let fade = GraphicsContext.Shading.linearGradient(
                    Gradient(stops: [
                        .init(color: scarlet.opacity(0.85), location: 0),
                        .init(color: scarlet.opacity(0.18), location: 0.23),
                        .init(color: .clear, location: 1)
                    ]), startPoint: .zero, endPoint: CGPoint(x: 108, y: 0)
                )
                var fault = Path()
                var fragments = Path()
                fault.move(to: CGPoint(x: 5, y: 0))
                for i in 0...Int(size.height / 9) {
                    let n = CGFloat(i + (right ? 37 : 0))
                    let x = 9 + 6 * sin(n * 0.43) + 4 * sin(n * 2.17)
                    let y = CGFloat(i * 9)
                    let point = CGPoint(x: x, y: y)
                    fault.addLine(to: point)
                    if (i + (right ? 3 : 0)).isMultiple(of: 8) {
                        let rise: CGFloat = sin(n) < 0 ? -1 : 1
                        fault.addLines([point, CGPoint(x: x + 17, y: y + 13 * rise),
                                        CGPoint(x: x + 14, y: y + 21 * rise), CGPoint(x: x + 47, y: y + 29 * rise),
                                        CGPoint(x: x + 95, y: y + 65 * rise)])
                        fault.move(to: point)
                    }
                    let length = 3 + 22 * abs(cos(n * 1.7))
                    fragments.addRect(CGRect(x: x, y: y + 2, width: length, height: i.isMultiple(of: 5) ? 3 : 1))
                    fragments.addRect(CGRect(x: x + length + 4, y: y + 2, width: 4, height: 2))
                }
                edge.stroke(fault, with: fade, lineWidth: 1)
                edge.opacity = 0.48
                edge.fill(fragments, with: fade)
            }
        }
    }
}
