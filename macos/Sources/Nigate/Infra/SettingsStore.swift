import Foundation
import NigateFSKitCore

/// 同一进程的设置和背景共用一个目录。即使上次强制退出未能清理，也不复用临时配置。
struct NigateProfile: Sendable {
    static let current = NigateProfile(arguments: CommandLine.arguments)

    let isFresh: Bool
    private let directory: URL

    init(arguments: [String], applicationSupport: URL = .applicationSupportDirectory,
         temporaryDirectory: URL = FileManager.default.temporaryDirectory) {
        isFresh = NigateLaunchOptions.usesFreshProfile(arguments: arguments)
        directory = isFresh
            ? temporaryDirectory.appending(component: "Nigate-fresh-\(UUID().uuidString)", directoryHint: .isDirectory)
            : applicationSupport.appending(component: "Nigate", directoryHint: .isDirectory)
    }

    var settingsURL: URL { directory.appending(component: "settings.json") }
    var backgroundsDirectory: URL { directory.appending(component: "Backgrounds", directoryHint: .isDirectory) }
    var contentPacksDirectory: URL { directory.appending(component: "ContentPacks", directoryHint: .isDirectory) }

    func discardIfTemporary() {
        guard isFresh else { return }
        try? FileManager.default.removeItem(at: directory)
    }
}

enum SettingsStore {
    static func load(from url: URL = NigateProfile.current.settingsURL,
                     isFresh: Bool = NigateProfile.current.isFresh) -> AppSettings {
        var settings = AppSettings()
        guard let data = try? Data(contentsOf: url),
              let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return settings
        }
        // 共享设置中已有系统授权偏好时，源码版或缺少服务的版本也不能自动改用密码。
        if let mode = raw["authorizationMode"] {
            settings.authorizationMode = (mode as? String) == MountAuthorizationMode.password.rawValue ? .password : .system
        }
        if let value = raw["keepAuthorization"] as? Bool { settings.keepAuthorization = value }
        // 旧「暂时记住」改用本次运行；旧「不记住」和未知选项都不预选复选框。
        if let value = raw["passwordRetention"] {
            if let mode = (value as? String).flatMap(PasswordRetention.init(rawValue:)) {
                if PasswordRetention.available(isFresh: isFresh).contains(mode) {
                    settings.passwordRetention = mode
                }
                settings.rememberPassword = raw["rememberPassword"] as? Bool ?? true
            } else {
                settings.rememberPassword = (value as? String) == "temporary"
            }
        } else if let save = raw["savePassword"] as? Bool {
            settings.rememberPassword = save
        }
        if let value = raw["startupTab"] as? String {
            settings.startupTab = AppTab(rawValue: value) ?? .dependencies
        }
        if let value = raw[AppSettings.CodingKeys.trayMainWindowBehavior.rawValue] as? String,
           let behavior = TrayMainWindowBehavior(rawValue: value) {
            settings.trayMainWindowBehavior = behavior
        }
        if let value = raw["language"] as? String {
            settings.language = AppLanguage(rawValue: value) ?? .system
        }
        if let value = raw["autoStart"] as? Bool { settings.autoStart = value }
        if let value = raw["preventSleep"] as? Bool { settings.preventSleep = value }
        if let value = raw["keepAwake"] as? Bool { settings.keepAwake = value }
        if let value = raw[AppSettings.CodingKeys.restoreStatusLock.rawValue] as? Bool {
            settings.restoreStatusLock = value
        }
        if let value = raw[AppSettings.CodingKeys.protectInteractionMode.rawValue] as? String,
           let mode = ProtectInteractionMode(rawValue: value) {
            settings.protectInteractionMode = mode
        }
        if let value = raw["manuallyReadOnlyDevices"] as? [String] {
            settings.manuallyReadOnlyDevices = value
        }
        settings.deviceCardOrder = raw[AppSettings.CodingKeys.deviceCardOrder.rawValue] as? [String]
        if let value = raw["mountBackend"] as? String {
            // 首次探测晚于偏好加载；后端可用性由 MountService 在操作时校验。
            settings.mountBackend = NigateMountBackend(rawValue: value) ?? .ntfs3gCompatibility
        }
        if let value = raw["themeIsLight"] as? Bool { settings.themeIsLight = value }
        settings.liteSkinsUnlocked = raw[AppSettings.CodingKeys.liteSkinsUnlocked.rawValue] as? Bool ?? false
        if let id = raw[AppSettings.CodingKeys.skinID.rawValue] as? String {
            settings.skinID = SkinImageStore.migratedSkinID(id)
        }
        settings.customSkinOrder = raw[AppSettings.CodingKeys.customSkinOrder.rawValue] as? [String]
        if let value = raw["confirmBatchActions"] as? Bool { settings.confirmBatchActions = value }
        if let value = raw["confirmEject"] as? Bool { settings.confirmEject = value }
        if let value = raw[AppSettings.CodingKeys.trayActivityPulse.rawValue] as? Bool {
            settings.trayActivityPulse = value
        }
        if let value = raw[AppSettings.CodingKeys.trayOperationRing.rawValue] as? Bool {
            settings.trayOperationRing = value
        }
        if let value = raw[AppSettings.CodingKeys.dynamicIslandHints.rawValue] as? Bool {
            settings.dynamicIslandHints = value
        }
        if let value = raw[AppSettings.CodingKeys.dynamicIslandCancellationHints.rawValue] as? Bool {
            settings.dynamicIslandCancellationHints = value
        }
        if let value = raw["trayListHeight"] as? Double, value > 0 {
            settings.trayListHeight = value
        } else if let value = raw["trayListHeight"] as? Int, value > 0 {
            settings.trayListHeight = Double(value)
        }
        return settings
    }

    static func save(_ settings: AppSettings, to url: URL = NigateProfile.current.settingsURL) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(settings) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
