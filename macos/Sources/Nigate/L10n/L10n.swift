import Foundation
import NigateFSKitCore

enum L10n {
    private static let table = LockedValue<[String: Any]>([:])
    private static let resolved = LockedValue<AppLanguage>(.zhCN)
    private static let englishTable = LockedValue(load(.en))

    static var language: AppLanguage { resolved.value }

    static func apply(_ preferred: AppLanguage) {
        let selected = resolve(preferred)
        resolved.set(selected)
        table.set(load(selected))
    }

    /// 两种活动都按卷计数。俄语、乌克兰语的 11–14 不按末位数字变格。
    static func volumeActivity(_ key: String, count: Int) -> String {
        let form: String
        switch language {
        case .ru, .uk:
            switch (count % 100, count % 10) {
            case (11...14, _): form = "other"
            case (_, 1): form = "one"
            case (_, 2...4): form = "few"
            default: form = "other"
            }
        case .fr, .ptBR:
            form = count == 0 || count == 1 ? "one" : "other"
        default:
            form = count == 1 ? "one" : "other"
        }
        let volumes = t("status.volumeCount.\(form)", ["count": String(count)])
        return t(key, ["volumes": volumes])
    }

    static func resolve(_ preferred: AppLanguage) -> AppLanguage {
        if preferred != .system { return preferred }
        return systemLanguage(for: Locale.preferredLanguages.first ?? "zh-CN")
    }

    static func systemLanguage(for identifier: String) -> AppLanguage {
        let language = Locale.Language(identifier: identifier)
        switch language.languageCode?.identifier {
        case "ja": return .ja
        case "ko": return .ko
        case "de": return .de
        case "en": return .en
        case "ru": return .ru
        case "uk": return .uk
        case "es": return .esMX
        case "pt": return .ptBR
        case "fr": return .fr
        case "zh" where language.script?.identifier == "Hant": return .zhTW
        default: return .zhCN
        }
    }

    static func t(_ key: String, _ params: [String: String] = [:]) -> String {
        var text = translation(key, in: table.value) ?? key
        for (name, replacement) in params {
            text = text.replacingOccurrences(of: "{\(name)}", with: replacement)
        }
        return text
    }

    /// 主窗口页首和托盘批量操作按钮统一使用英文，简体中文和正体中文保留原文。其他位置仍按当前语言翻译。
    static func paneActionTitle(_ key: String) -> String {
        if language == .zhCN || language == .zhTW { return t(key) }
        // 仅缩短按钮上的英文，朗读与确认弹窗仍使用完整译文。
        switch key {
        case "devices.mountAll": return "All Writable"
        case "devices.restoreAllReadOnly": return "All Read-Only"
        default: return translation(key, in: englishTable.value) ?? t(key)
        }
    }

    private static func translation(_ key: String, in strings: [String: Any]) -> String? {
        var value: Any? = strings
        for part in key.split(separator: ".") {
            value = (value as? [String: Any])?[String(part)]
        }
        return value as? String
    }

    // SwiftUI 的自定义菜单命令共用同一 action，切换语言后仍可能保留旧标题。
    static func keysByTranslation(_ keys: [String]) -> [String: String] {
        var result: [String: String] = [:]
        for language in AppLanguage.allCases where language != .system {
            let strings = load(language)
            let app = translation("app.title", in: strings) ?? "Nigate"
            for key in keys {
                guard let title = translation(key, in: strings) else { continue }
                // 系统的「隐藏」命令使用已展开的应用名，不能用带占位符的模板反查。
                result[title.replacingOccurrences(of: "{app}", with: app)] = key
            }
        }
        return result
    }

    static var systemAuthorizationUnavailable: String {
        t("settings.authorization.failed", ["section": t("settings.experimental")])
    }

    static func fsKitDiagnosticText(_ diagnostic: NigateFSKitControlPlaneDiagnostic) -> String {
        switch diagnostic {
        case .controlPlaneUnavailable:
            return t("dependencies.fsKit.diagnosticUnavailable")
        case let .unsupportedSystem(current):
            return t("dependencies.fsKit.diagnosticUnsupportedSystem", [
                "version": "\(current.major).\(current.minor).\(current.patch)"
            ])
        case .extensionDisabled:
            return t("dependencies.fsKit.diagnosticExtensionDisabled")
        case .extensionNotBundled:
            return t("dependencies.fsKit.diagnosticExtensionNotBundled")
        case .extensionNotRegistered:
            return t("dependencies.fsKit.diagnosticExtensionNotRegistered")
        case .moduleEntitlementMissing:
            return t("dependencies.fsKit.diagnosticModuleEntitlementMissing")
        case .moduleSignatureUnverified:
            return t("dependencies.fsKit.diagnosticModuleSignatureUnverified")
        }
    }

    // SwiftPM 始终复制源码资源。只有内置模式允许回退到 Bundle，避免绕过下载或禁用状态。
    enum GuideSource { case bundled, none, installed(InstalledGuidePack) }
    static let guideSource = LockedValue<GuideSource>(.bundled)

    @MainActor
    static func helpMarkdown() -> String {
        helpMarkdown(locale: resolved.value.rawValue, includeSpecial: true)
    }

    static func helpMarkdown(locale: String?, includeSpecial: Bool) -> String {
        func read(_ stem: String) -> String? {
            let localized = locale.flatMap { resource("Help/\(stem).\($0).md") }
            guard let url = localized ?? resource("Help/\(stem).md") else { return nil }
            return try? String(contentsOf: url, encoding: .utf8)
        }

        guard let guide = read("help") else {
            return L10n.t("help.loadError", ["error": "missing"])
        }
        guard includeSpecial, let special = read("cyberpunk2027/special"), !special.isEmpty else {
            return guide
        }
        // 两份 Markdown 共用 Help/ 作为资源根目录，合并后再解析目录、搜索与媒体。
        return guide + (guide.hasSuffix("\n") ? "\n" : "\n\n") + special
    }

    static func resource(_ relative: String) -> URL? {
        let prefix = "Help/cyberpunk2027/"
        if relative.hasPrefix(prefix) {
            switch guideSource.value {
            case .bundled: break
            case .none: return nil
            case .installed(let pack): return pack.resource(String(relative.dropFirst(prefix.count)))
            }
        }
        if let url = Bundle.module.url(forResource: relative, withExtension: nil) {
            return url
        }
        let parts = relative.split(separator: "/").map(String.init)
        guard let filename = parts.last else {
            return Bundle.main.url(forResource: relative, withExtension: nil)
        }
        let directory = parts.dropLast().joined(separator: "/")
        let ext = (filename as NSString).pathExtension
        let stem = (filename as NSString).deletingPathExtension
        if !directory.isEmpty,
           let url = Bundle.module.url(
            forResource: stem,
            withExtension: ext.isEmpty ? nil : ext,
            subdirectory: directory
           ) {
            return url
        }
        return Bundle.main.url(forResource: relative, withExtension: nil)
    }

    private static func load(_ language: AppLanguage) -> [String: Any] {
        let file = language == .system ? "zh-CN" : language.rawValue
        let url = Bundle.module.url(forResource: file, withExtension: "json", subdirectory: "Locales")
            ?? Bundle.module.url(forResource: "zh-CN", withExtension: "json", subdirectory: "Locales")
        guard let url, let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return json
    }
}
