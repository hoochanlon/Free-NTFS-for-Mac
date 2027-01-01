import AppKit

/// 查找和排版使用相同的可见文本，避免 Markdown 标记或链接地址造成范围偏移。
/// `{sf:puzzlepiece.extension}` 换成系统符号；`{sf:circle.fill:green}` 带颜色。
/// `{icon:cyber-eye}`、`{icon:bilibili}` 等内置 SVG 和系统符号一样只占一个字符。
enum HelpInlineText {
    // 不可断空格让脚注图标紧跟前文；查找和排版都按同一段行内 Markdown 处理。
    static let footnoteIcon = "\u{00A0}[{sf:info.circle:link}](#footnote)"

    static let symbolToken = try! NSRegularExpression(
        pattern: #"\{(?:sf:([A-Za-z0-9.]+)(?::([a-z]+))?|icon:(cyber-eye|bilibili|youtube-1|bbc-news|zhihu|wikipedia|spotify))\}"#
    )

    static func parse(_ source: String) -> NSAttributedString {
        let text = source.replacingOccurrences(of: "<img\\b[^>]*>", with: "", options: .regularExpression)
        return (try? NSAttributedString(
            markdown: Data(text.utf8),
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? NSAttributedString(string: text)
    }

    /// 与画面替换后的长度一致：每个符号占一个对象替换符，查找不必真的画图标。
    static func searchableString(_ source: String) -> NSString {
        let parsed = parse(source).string as NSString
        return symbolToken.stringByReplacingMatches(
            in: parsed as String, options: [],
            range: NSRange(location: 0, length: parsed.length),
            withTemplate: "\u{FFFC}"
        ) as NSString
    }

    private static func inlineIcon(symbol: String?, asset: String?, font: NSFont, tint: NSColor?) -> NSImage? {
        if let asset, let url = Bundle.module.url(forResource: asset, withExtension: "svg", subdirectory: "Icons"),
           let icon = NSImage(contentsOf: url) {
            // 媒体标志保留原色和宽高比；Bilibili 图标自带留白，稍作放大。
            if asset != "cyber-eye" {
                let height = font.pointSize * (asset == "bilibili" ? 1.25 : 1)
                let aspect = icon.size.width / max(icon.size.height, 1)
                icon.size = NSSize(width: height * aspect, height: height)
                icon.isTemplate = false
                return icon
            }
            icon.size = NSSize(width: font.pointSize, height: font.pointSize)
            return painted(icon, maxHeight: font.pointSize, tint: nil)
        }
        let name = symbol ?? (asset == "cyber-eye" ? "eye" : "link")
        guard let icon = NSImage(systemSymbolName: name, accessibilityDescription: name)?
            .withSymbolConfiguration(.init(pointSize: font.pointSize, weight: .medium)) else { return nil }
        return painted(icon, maxHeight: font.pointSize, tint: tint)
    }

    /// 普通行内附件和独立图例都从同一个标记读取符号、颜色和资源名。
    struct Symbol {
        let name: String?
        let tintName: String?
        let asset: String?

        init(_ match: NSTextCheckingResult, in text: NSString) {
            func field(_ index: Int) -> String? {
                let range = match.range(at: index)
                return range.location == NSNotFound ? nil : text.substring(with: range)
            }
            name = field(1)
            tintName = field(2)
            asset = field(3)
        }

        var tint: NSColor? { symbolTint(tintName) }

        func image(font: NSFont) -> NSImage? {
            inlineIcon(symbol: name, asset: asset, font: font, tint: tint)
        }
    }

    static func embedSymbols(in text: NSMutableAttributedString, font: NSFont, color: NSColor) {
        let ns = text.string as NSString
        let matches = symbolToken.matches(
            in: text.string, options: [], range: NSRange(location: 0, length: ns.length)
        )
        for match in matches.reversed() {
            let symbol = Symbol(match, in: ns)
            let tint = symbol.tint
            guard let image = symbol.image(font: font) else { continue }
            let attachment = NSTextAttachment()
            attachment.image = image
            // 附件原点相对文字基线，让图标中心对齐正文大写字母的中线。
            let y = (font.capHeight - image.size.height) / 2
            attachment.bounds = NSRect(origin: NSPoint(x: 0, y: y), size: image.size)
            let chip = NSMutableAttributedString(attachment: attachment)
            let range = NSRange(location: 0, length: chip.length)
            chip.addAttributes([.font: font, .foregroundColor: tint ?? color], range: range)
            if let link = text.attribute(.link, at: match.range.location, effectiveRange: nil) {
                chip.addAttribute(.link, value: link, range: range)
            }
            text.replaceCharacters(in: match.range, with: chip)
        }
    }

    private static func symbolTint(_ name: String?) -> NSColor? {
        switch name {
        case "link": .linkColor
        case "green": .systemGreen
        case "orange": .systemOrange
        case "gray", "grey": .systemGray
        case "red": .systemRed
        default: nil
        }
    }

    private static func painted(_ symbol: NSImage, maxHeight: CGFloat, tint: NSColor?) -> NSImage {
        let scale = min(1, maxHeight / max(symbol.size.height, 1))
        let size = NSSize(width: symbol.size.width * scale, height: symbol.size.height * scale)
        let rect = NSRect(origin: .zero, size: size)
        let image = NSImage(size: size)
        image.lockFocus()
        symbol.draw(in: rect)
        if let tint {
            tint.set()
            rect.fill(using: .sourceAtop)
        }
        image.unlockFocus()
        image.isTemplate = tint == nil
        return image
    }
}
