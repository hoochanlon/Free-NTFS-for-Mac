import SwiftUI

extension EnvironmentValues {
    // 仅在手册正文中覆盖；依赖页等其他位置的代码仍可选中。
    @Entry var allowsContentTextSelection = true
}

struct ContentTextSelection: ViewModifier {
    @Environment(\.allowsContentTextSelection) private var allowed

    func body(content: Content) -> some View {
        if allowed {
            content.textSelection(.enabled)
        } else {
            content.textSelection(.disabled)
        }
    }
}

struct HighlightedCodeText: View {
    let source: String
    var language: String = ""
    var highlights = HelpTextHighlights()
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        highlighted
            .font(.system(.body, design: .monospaced))
            .modifier(ContentTextSelection())
    }

    private var highlighted: Text {
        let spans = CodeHighlight.spans(in: source, language: language)
        let dark = colorScheme == .dark
        var text = AttributedString()
        for span in spans {
            var piece = AttributedString(span.text)
            piece.foregroundColor = span.kind.color(dark: dark)
            text.append(piece)
        }
        // 命中可能跨越多个语法着色片段，按整段源码的范围叠加底色。
        for range in highlights.ranges {
            guard let indices = Range<AttributedString.Index>(range, in: text) else { continue }
            text[indices].backgroundColor = range == highlights.current
                ? Color.orange.opacity(0.68) : Color.yellow.opacity(0.33)
        }
        return Text(text)
    }
}

private extension CodeSpanKind {
    func color(dark: Bool) -> Color {
        switch self {
        case .plain:
            .primary
        case .comment:
            rgb(dark ? 0x8B949E : 0x57606A)
        case .string:
            rgb(dark ? 0xA5D6FF : 0x0A3069)
        case .variable:
            rgb(dark ? 0xFFA657 : 0x953800)
        case .number, .attr:
            rgb(dark ? 0x79C0FF : 0x0550AE)
        case .keyword, .builtin:
            rgb(dark ? 0xFF7B72 : 0xCF222E)
        case .title:
            rgb(dark ? 0xD2A8FF : 0x6639BA)
        }
    }
}

private func rgb(_ hex: Int) -> Color {
    Color(
        .sRGB,
        red: Double((hex >> 16) & 0xFF) / 255,
        green: Double((hex >> 8) & 0xFF) / 255,
        blue: Double(hex & 0xFF) / 255
    )
}
