import AppKit

/// 查找和排版使用相同的可见文本，避免 Markdown 标记或链接地址造成范围偏移。
/// `{sf:puzzlepiece.extension}` 换成系统符号；`{sf:circle.fill:green}` 带颜色。
/// `{icon:cyber-eye}`、`{icon:bilibili}` 等内置 SVG 和系统符号一样只占一个字符。
enum HelpInlineText {
    static let symbolToken = try! NSRegularExpression(
        pattern: #"\{(?:sf:([A-Za-z0-9.]+)(?::([a-z]+))?|icon:(cyber-eye|bilibili))\}"#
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
            // SVG 使用 1em 尺寸。Bilibili 图标自带留白，按原色绘制，不随链接变蓝。
            if asset == "bilibili" {
                let side = font.pointSize * 1.25
                icon.size = NSSize(width: side, height: side)
                icon.isTemplate = false
                return icon
            }
            icon.size = NSSize(width: font.pointSize, height: font.pointSize)
            return painted(icon, maxHeight: font.pointSize, tint: nil)
        }
        let name = symbol ?? (asset == "bilibili" ? "link" : "eye")
        guard let icon = NSImage(systemSymbolName: name, accessibilityDescription: name)?
            .withSymbolConfiguration(.init(pointSize: font.pointSize, weight: .medium)) else { return nil }
        return painted(icon, maxHeight: font.pointSize, tint: tint)
    }

    static func embedSymbols(in text: NSMutableAttributedString, font: NSFont, color: NSColor) {
        let ns = text.string as NSString
        let matches = symbolToken.matches(
            in: text.string, options: [], range: NSRange(location: 0, length: ns.length)
        )
        for match in matches.reversed() {
            let name = match.range(at: 1).location == NSNotFound ? nil : ns.substring(with: match.range(at: 1))
            let tintName = match.range(at: 2).location == NSNotFound ? nil : ns.substring(with: match.range(at: 2))
            let asset = match.range(at: 3).location == NSNotFound ? nil : ns.substring(with: match.range(at: 3))
            let tint = symbolTint(tintName)
            guard let image = inlineIcon(symbol: name, asset: asset, font: font, tint: tint) else { continue }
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
