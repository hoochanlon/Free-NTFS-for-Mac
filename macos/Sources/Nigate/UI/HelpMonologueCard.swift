import AppKit
import SwiftUI

struct HelpMonologueCard: View {
    let monologue: HelpMonologue
    let blockID: Int
    let font: NSFont
    let literaryFont: NSFont
    let originalHighlights: HelpTextHighlights
    let attributionHighlights: HelpTextHighlights

    @State private var showsTranslation = false
    @State private var hoveringTranslation = false

    private let mist = Color(red: 0.66, green: 0.86, blue: 0.95)

    private var quoteFont: NSFont {
        let descriptor = font.fontDescriptor.withDesign(.serif) ?? font.fontDescriptor
        return NSFont(descriptor: descriptor, size: literaryFont.pointSize) ?? .systemFont(ofSize: literaryFont.pointSize)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "quote.opening").font(.title2)
                Rectangle().fill(mist.opacity(0.25)).frame(height: 1)
                Image(systemName: "cloud.rain.fill")
            }
            .foregroundStyle(mist)
            .accessibilityHidden(true)

            HelpMarkdownText(
                source: monologue.original, font: quoteFont, color: .white,
                lineSpacing: 6, alignment: .natural, highlights: originalHighlights, isLiteral: true
            )
            if let translation = monologue.translation {
                translationControl(translation)
            }

            HelpMarkdownText(
                source: monologue.attribution, font: font, color: NSColor(mist),
                alignment: .right, highlights: attributionHighlights, isLiteral: true
            )
            .id(HelpScrollTarget.fragment(blockID, .item(0)))
        }
        .padding(24)
        .frame(maxWidth: HelpImageLayout.filmWidth)
        .background(LinearGradient(
            colors: [Color(red: 0.10, green: 0.20, blue: 0.27), Color(red: 0.025, green: 0.045, blue: 0.08)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        ))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(mist.opacity(0.25))
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
    }

    private func translationControl(_ translation: HelpMonologue.Translation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                showsTranslation.toggle()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "character.bubble")
                    Text(translation.label)
                    Rectangle().fill(mist.opacity(0.25)).frame(height: 1)
                    Image(systemName: showsTranslation ? "chevron.up" : "chevron.down")
                }
                .font(.callout.weight(.medium))
                .foregroundStyle(mist)
                .padding(.vertical, 8)
                .background {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(mist.opacity(hoveringTranslation ? 0.09 : 0))
                        .padding(.horizontal, -8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hoveringTranslation = $0 }
            .accessibilityLabel(Text(translation.label))

            if showsTranslation {
                HelpMarkdownText(
                    source: translation.text, font: literaryFont,
                    color: NSColor(srgbRed: 230 / 255, green: 237 / 255, blue: 243 / 255, alpha: 1),
                    lineSpacing: 8, alignment: .natural, tracking: 0.4, isLiteral: true
                )
            }
        }
    }
}
