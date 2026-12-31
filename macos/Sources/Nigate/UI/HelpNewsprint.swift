import AppKit
import SwiftUI

struct HelpNewsprint: View {
    let paragraphs: [String]
    let blockID: Int
    let font: NSFont
    let highlights: (HelpTextPart) -> HelpTextHighlights

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    // 让 TextKit 随窗口外观切换油墨色，不替换文本或重置选区。
    private static let ink = NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua {
            return NSColor(srgbRed: 0.92, green: 0.90, blue: 0.86, alpha: 1)
        }
        return NSColor(srgbRed: 41 / 255, green: 40 / 255, blue: 35 / 255, alpha: 1)
    }

    var body: some View {
        let chinese = L10n.language == .zhCN || L10n.language == .zhTW || L10n.language == .system
        VStack(alignment: .leading, spacing: 15) {
            ForEach(paragraphs.indices, id: \.self) { index in
                let part = HelpTextPart.item(index)
                HelpMarkdownText(
                    source: paragraphs[index], font: font, color: Self.ink,
                    lineSpacing: 8, alignment: .justified, firstLineIndent: chinese ? 2 * font.pointSize : 0,
                    highlights: highlights(part)
                )
                .id(HelpScrollTarget.fragment(blockID, part))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 22)
        .frame(maxWidth: HelpImageLayout.width)
        .background {
            paper
                .clipShape(PaperEdge())
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.22 : 0.12), radius: 1.6, y: 1.3)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
    }

    private var paper: some View {
        let dark = colorScheme == .dark
        return ZStack {
            dark ? Color(red: 0.20, green: 0.19, blue: 0.17)
                 : Color(red: 241 / 255, green: 239 / 255, blue: 232 / 255)
            if contrast != .increased {
                if let grain = Self.grain {
                    Image(decorative: grain, scale: 2)
                        .resizable(resizingMode: .tile)
                        .opacity(0.055)
                }
                // 背面只透出极淡的镜像分栏；不引入额外的文本控件、搜索结果或朗读内容。
                Canvas { context, size in
                    let type = context.resolve(Text(verbatim: paragraphs.joined(separator: "\n"))
                        .font(.system(size: 12, design: .serif))
                        .foregroundColor(dark ? .white : .black))
                    let column = size.width / 3
                    for index in 0..<3 {
                        let x = CGFloat(index) * column
                        let y = CGFloat(index) * -23 - 8
                        context.draw(type, in: CGRect(x: x, y: y, width: max(1, column - 12), height: size.height - y))
                    }
                }
                .scaleEffect(x: -1, y: 1)
                .blur(radius: 0.55)
                .opacity(dark ? 0.023 : 0.035)
            }
        }
    }

    // 一次生成灰度小样，按原尺寸平铺，长译文和窗口缩放都不会拉伸纸纤维。
    private static let grain: CGImage? = {
        let side = 320
        guard let bitmap = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                                     bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(),
                                     bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let pixels = bitmap.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        var noise = PaperNoise()
        for index in 0..<(side * side) { pixels[index] = UInt8(noise.next() * 256) }
        bitmap.setLineWidth(1.1)
        for tone: CGFloat in [0, 1] {
            bitmap.setStrokeColor(gray: tone, alpha: 0.85)
            for _ in 0..<780 {
                let x = noise.next() * CGFloat(side)
                let y = noise.next() * CGFloat(side)
                bitmap.move(to: CGPoint(x: x, y: y))
                bitmap.addLine(to: CGPoint(x: x + noise.next() * 9, y: y + noise.next() * 6 - 3))
            }
            bitmap.strokePath()
        }
        return bitmap.makeImage()
    }()
}

// 固定种子，滚动和重绘时纸边不会闪动。
private struct PaperNoise {
    private var state: UInt32 = 2027

    mutating func next() -> CGFloat {
        state = state &* 1664525 &+ 1013904223
        return CGFloat(state) / 4294967296
    }
}

private struct PaperEdge: Shape {
    func path(in rect: CGRect) -> Path {
        guard rect.width > 2, rect.height > 2 else { return Path(rect) }
        let r = rect.insetBy(dx: 0.55, dy: 0.55)
        var noise = PaperNoise()
        var path = Path()
        path.move(to: r.origin)
        for x in stride(from: r.minX + 2, to: r.maxX, by: 2) {
            path.addLine(to: CGPoint(x: x, y: r.minY + noise.next() - 0.5))
        }
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        for y in stride(from: r.minY + 2, to: r.maxY, by: 2) {
            path.addLine(to: CGPoint(x: r.maxX + noise.next() - 0.5, y: y))
        }
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        for x in stride(from: r.maxX - 2, to: r.minX, by: -2) {
            path.addLine(to: CGPoint(x: x, y: r.maxY + noise.next() - 0.5))
        }
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        for y in stride(from: r.maxY - 2, to: r.minY, by: -2) {
            path.addLine(to: CGPoint(x: r.minX + noise.next() - 0.5, y: y))
        }
        path.closeSubpath()
        return path
    }
}
