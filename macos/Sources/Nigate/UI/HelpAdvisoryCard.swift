import SwiftUI
import AppKit

struct HelpAdvisoryCard: View {
    let advisory: HelpReadingAdvisory
    let blockID: Int
    let font: NSFont
    let highlights: (HelpTextPart) -> HelpTextHighlights

    private let panel = HelpCutCornerPanel(cut: 16)
    private let yellow = NSColor(srgbRed: 253 / 255, green: 205 / 255, blue: 6 / 255, alpha: 1)
    private let red = NSColor(srgbRed: 1, green: 0.40, blue: 0.42, alpha: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            VStack(alignment: .leading, spacing: 14) {
                HelpRatingRow(slides: advisory.badges)
                text(advisory.summary, at: 1, font: font, color: NSColor(white: 0.94, alpha: 1), spacing: 5)
                photosensitivityWarning
                text(advisory.recommendation, at: 4,
                     font: .systemFont(ofSize: font.pointSize + 1, weight: .bold), color: yellow)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .background(Color(red: 0.06, green: 0.06, blue: 0.07))
        .clipShape(panel)
        .overlay {
            panel.stroke(Color(nsColor: yellow), lineWidth: 1.5).allowsHitTesting(false)
        }
        .environment(\.colorScheme, .dark)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(.black)
                .accessibilityHidden(true)
            text(advisory.title, at: 0, font: .systemFont(ofSize: font.pointSize + 4, weight: .heavy), color: .black)
                .fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: 0)
            HazardStripes()
                .fill(.black)
                .frame(maxWidth: 120)
                .frame(height: 18)
                .accessibilityHidden(true)
            if let age = advisory.badges.first?.alt {
                Text(verbatim: age)
                    .font(.system(size: 20, weight: .black, design: .monospaced))
                    .foregroundStyle(Color(nsColor: yellow))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(.black, in: HelpCutCornerPanel(cut: 6))
                    .fixedSize()
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(Color(nsColor: yellow))
    }

    private var photosensitivityWarning: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "bolt.trianglebadge.exclamationmark.fill")
                    .foregroundStyle(Color(nsColor: red))
                    .accessibilityHidden(true)
                text(advisory.warningTitle, at: 2, font: .systemFont(ofSize: font.pointSize, weight: .bold), color: red)
            }
            text(advisory.warning, at: 3, font: font, color: NSColor(white: 0.97, alpha: 1), spacing: 4)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.21, green: 0.065, blue: 0.09))
        .overlay(alignment: .leading) {
            Rectangle().fill(Color(nsColor: red)).frame(width: 3)
        }
    }

    private func text(_ source: String, at index: Int, font: NSFont, color: NSColor, spacing: CGFloat = 0) -> some View {
        let part = HelpTextPart.item(index)
        return HelpMarkdownText(
            source: source, font: font, color: color, lineSpacing: spacing,
            reportsIdealWidth: true, highlights: highlights(part)
        )
        .id(HelpScrollTarget.fragment(blockID, part))
    }

    private struct HazardStripes: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            let slant = rect.height * 0.6
            for x in stride(from: rect.maxX, through: rect.minX + slant + 7, by: -14) {
                path.addLines([
                    CGPoint(x: x, y: rect.minY), CGPoint(x: x - slant, y: rect.maxY),
                    CGPoint(x: x - slant - 7, y: rect.maxY), CGPoint(x: x - 7, y: rect.minY)
                ])
                path.closeSubpath()
            }
            return path
        }
    }
}

/// 保持标识等高，按整行、四列、两列依次换行，避免把最后一枚单独挤到下一行。
struct HelpRatingRow: View {
    let slides: [HelpSlide]
    @Environment(\.helpIntroImages) private var introImages

    var body: some View {
        let images = HelpImageLayout.previewImages(slides, prepared: introImages?.images ?? [:])
        if !images.isEmpty {
            ViewThatFits(in: .horizontal) {
                badges(images, columns: images.count)
                badges(images, columns: 4)
                badges(images, columns: 2)
                badges(images, columns: 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func badges(_ images: [HelpPreviewImage], columns: Int) -> some View {
        let height: CGFloat = 68
        let starts = Array(stride(from: 0, to: images.count, by: columns))
        return Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(starts, id: \.self) { start in
                GridRow {
                    ForEach(images[start...].prefix(columns)) { item in
                        Image(nsImage: item.image)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: height * item.ratio, height: height)
                            .padding(.trailing, item.id == 0 && starts.count == 1 ? 6 : 0)
                            .accessibilityLabel(Text(verbatim: slides[item.id].alt))
                    }
                }
            }
        }
    }
}
