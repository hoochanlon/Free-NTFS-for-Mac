import Foundation
import NigateFSKitCore

enum SettingsStore {
    private static var url: URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let dir = root.appendingPathComponent("Nigate", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("settings.json")
    }

    static func load(from url: URL = SettingsStore.url) -> AppSettings {
        var settings = AppSettings()
        guard let data = try? Data(contentsOf: url),
              let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return settings
        }
        if let value = raw["savePassword"] as? Bool { settings.savePassword = value }
        if let value = raw["startupTab"] as? String {
            settings.startupTab = AppTab(rawValue: value) ?? .dependencies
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

    static func save(_ settings: AppSettings, to url: URL = SettingsStore.url) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(settings) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
