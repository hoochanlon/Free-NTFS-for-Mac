import Foundation
import SwiftParser
import SwiftSyntax

// 只检查 Swift 代码，忽略注释、字符串、翻译和手册内容。保留 .help 枚举值及帮助菜单。
func violation(_ token: TokenSyntax) -> String? {
    guard case .identifier(let raw) = token.tokenKind else { return nil }
    let name = raw.hasPrefix("`") ? String(raw.dropFirst().dropLast()) : raw
    switch name {
    case "help":
        guard token.parent?.is(DeclReferenceExprSyntax.self) == true,
              token.nextToken(viewMode: .sourceAccurate)?.tokenKind == .leftParen else { return nil }
        return "请用 accessibilityLabel 或 accessibilityHint 提供朗读说明"
    case "NSTextView":
        // 允许系统控件的类型判断、参数和编辑命令。只约束新建控件与继承。
        if let inherited = token.parent?.parent?.as(InheritedTypeSyntax.self) {
            let subclass = inherited.parent?.parent?.parent?.as(ClassDeclSyntax.self)
            if subclass?.name.text == "NigateTextView" { return nil }
        } else {
            let next = token.nextToken(viewMode: .sourceAccurate)
            guard next?.tokenKind == .leftParen || (next?.tokenKind == .period &&
                next?.nextToken(viewMode: .sourceAccurate)?.text == "init") else { return nil }
        }
        return "请使用默认关闭网址提示的 NigateTextView"
    case "Link":
        guard token.parent?.is(DeclReferenceExprSyntax.self) == true ||
              token.parent?.is(IdentifierTypeSyntax.self) == true ||
              token.parent?.is(MemberTypeSyntax.self) == true else { return nil }
        return "SwiftUI.Link 会显示网址，请用 Button + openURL 并保留 .isLink 无障碍特征"
    case "addToolTip", "setToolTip", "toolTipForCell", "toolTipForItem", "headerToolTip", "toolTip":
        let next = token.nextToken(viewMode: .sourceAccurate)
        if next?.tokenKind == .equal, next?.nextToken(viewMode: .sourceAccurate)?.text == "nil" { return nil }
        // 富文本渲染时可以主动清除 .toolTip 属性。
        if let member = token.parent?.parent?.as(MemberAccessExprSyntax.self),
           let argument = member.parent?.as(LabeledExprSyntax.self),
           let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self),
           call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "removeAttribute" {
            return nil
        }
        return "请移除 AppKit 悬停提示，图片说明可保留在 alt 和无障碍标签中"
    case "displaysLinkToolTips", "allowsExpansionToolTips":
        let next = token.nextToken(viewMode: .sourceAccurate)
        guard next?.tokenKind == .equal, next?.nextToken(viewMode: .sourceAccurate)?.text != "false" else { return nil }
        return "请将 \(name) 设为 false"
    default:
        return nil
    }
}

let stamp = CommandLine.arguments[1]
var failed = false
for path in CommandLine.arguments.dropFirst(2) {
    let source = try String(contentsOfFile: path, encoding: .utf8)
    let tree = Parser.parse(source: source)
    for token in tree.tokens(viewMode: .sourceAccurate) {
        guard let message = violation(token) else { continue }
        let converter = SourceLocationConverter(fileName: path, tree: tree)
        let location = converter.location(for: token.positionAfterSkippingLeadingTrivia)
        print("\(path):\(location.line):\(location.column): error: Nigate 禁用悬停气泡。\(message)。")
        failed = true
    }
}
if failed { exit(1) }
// 构建标记使用空 Swift 文件，避免 SwiftPM 将检查结果当作资源打包。
try "// NoHoverTooltips: passed\n".write(toFile: stamp, atomically: true, encoding: .utf8)
