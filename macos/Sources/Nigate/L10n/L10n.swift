import Foundation
import NigateFSKitCore

enum L10n {
    private static let table = LockedValue<[String: Any]>([:])
    private static let resolved = LockedValue<AppLanguage>(.zhCN)

    static var language: AppLanguage { resolved.value }

    static func apply(_ preferred: AppLanguage) {
        let selected = resolve(preferred)
        resolved.set(selected)
        table.set(load(selected))
    }

    static func resolve(_ preferred: AppLanguage) -> AppLanguage {
        if preferred != .system { return preferred }
        return systemLanguage(for: Locale.preferredLanguages.first ?? "zh-CN")
    }

    static func systemLanguage(for identifier: String) -> AppLanguage {
        let language = Locale.Language(identifier: identifier)
        switch language.languageCode?.identifier {
        case "ja": return .ja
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
        case .extensionNotRegistered:
            return t("dependencies.fsKit.diagnosticExtensionNotRegistered")
        }
    }

    static func helpMarkdown() -> String {
        let name = "help.\(resolved.value.rawValue)"
        if let url = resource("Help/\(name).md") ?? resource("Help/help.md"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
        }
        return L10n.t("help.loadError", ["error": "missing"])
    }

    static func resource(_ relative: String) -> URL? {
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
