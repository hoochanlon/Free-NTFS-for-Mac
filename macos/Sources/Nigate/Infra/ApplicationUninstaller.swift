import AppKit
import Darwin
import Foundation
import NigateFSKitCore
import ServiceManagement

/// Full 和 Lite 共用配置、登录项和单实例锁。只有最后一份安装才清理共享内容。
@MainActor
struct ApplicationUninstaller {
    let app: URL
    let root: URL
    let library: URL
    let otherCopies: () -> Bool
    let unregister: () throws -> (() throws -> Void)?
    let clearPreferences: () throws -> Void
    let trash: (URL) throws -> Void

    static func current() throws -> Self {
        let app = Bundle.main.bundleURL
        guard Bundle.main.bundleIdentifier == appId,
              Bundle.main.executableURL?.path == app.appendingPathComponent("Contents/MacOS/Nigate").path
        else { throw AppError.failed("Run --uninstall from the installed Nigate app.") }
        let library = try FileManager.default.url(for: .libraryDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: false)
        return Self(app: app, root: URL(fileURLWithPath: "/"), library: library, otherCopies: {
            let homeApps = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
            return NSWorkspace.shared.urlsForApplications(withBundleIdentifier: appId).contains { url in
                url.path != app.path && (url.path.hasPrefix("/Applications/") || url.path.hasPrefix(homeApps.path + "/"))
                    && FileManager.default.fileExists(atPath: url.path)
            }
        }, unregister: {
            let service = SMAppService.mainApp
            guard service.status == .enabled || service.status == .requiresApproval else { return nil }
            try service.unregister()
            return { try service.register() }
        }, clearPreferences: {
            UserDefaults.standard.removePersistentDomain(forName: appId)
            guard !NigateProfile.current.isFresh else { return }
            try LoginKeychain().delete()
            LoginKeychainResidue.delete()
        }, trash: { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) })
    }

    private var applications: URL { root.appendingPathComponent("Applications") }
    private var support: URL { library.appendingPathComponent("Application Support/Nigate") }
    private var tool: CommandLineTool { CommandLineTool(bundleURL: app, root: root) }

    private func hasOtherCopy() throws -> Bool {
        for name in CommandLineTool.appNames where name != app.lastPathComponent {
            if try entry(applications.appendingPathComponent(name)) != nil { return true }
        }
        return otherCopies()
    }

    /// 不将权限错误当作文件不存在，也不沿着重定向的配置目录清理文件。
    private func entry(_ url: URL) throws -> stat? {
        var info = stat()
        if lstat(url.path, &info) == 0 { return info }
        if errno == ENOENT { return nil }
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }

    private func validateDirectories() throws {
        for directory in [library, support.deletingLastPathComponent(), support,
                          library.appendingPathComponent("Caches"), library.appendingPathComponent("Saved Application State")] {
            if let info = try entry(directory), info.st_mode & S_IFMT != S_IFDIR {
                throw AppError.failed("Not a directory: \(directory.path)")
            }
        }
    }

    private func checkVolumes(_ dependencies: Uninstaller) throws {
        try dependencies.checkVolumes()
        if try dependencies.drivers().contains(where: { $0.lowercased() == NigateFSKit.fileSystemName.lowercased() }) {
            throw AppError.failed("Eject NigateNTFS volumes before uninstalling Nigate.")
        }
    }

    func run(using dependencies: Uninstaller) throws -> Bool {
        guard CommandLineTool.appNames.contains(app.lastPathComponent),
              app.deletingLastPathComponent().path == applications.path,
              let original = try entry(app), tool.status() != .unavailable else {
            throw AppError.failed("Expected /Applications/Nigate.app or /Applications/Nigate-Lite.app.")
        }
        let shared = try hasOtherCopy()
        try validateDirectories()
        try checkVolumes(dependencies)
        let prompt = shared ? "settings.commandLineTool.removeAppOnly" : "settings.commandLineTool.removeApp"
        guard dependencies.confirm(L10n.t(prompt, ["app": app.path])) else { return false }

        try validateDirectories()
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        guard let lock = try InstanceLock.openLock(at: support.appendingPathComponent("instance.lock")) else {
            throw AppError.failed(L10n.t("settings.commandLineTool.quitFirst"))
        }
        defer { close(lock) }

        func recheck() throws {
            guard let current = try entry(app), current.st_dev == original.st_dev, current.st_ino == original.st_ino,
                  tool.status() != .unavailable, try hasOtherCopy() == shared else {
                throw AppError.failed("Nigate installation changed. Please retry.")
            }
            try validateDirectories()
            try checkVolumes(dependencies)
        }

        let removeDependencies = !shared && dependencies.confirm(L10n.t("settings.commandLineTool.removeDependencies"))
        try recheck()
        if removeDependencies {
            try dependencies.run(UninstallOptions())
            try recheck()
        }
        // 只有成功移入废纸篓后才清理配置。若操作中断，尝试恢复刚才移除的入口。
        var removedLink = false
        var restoreLogin: (() throws -> Void)?
        var restoreHelper: (() throws -> Void)?
        do {
            if tool.status() == .installed {
                try tool.removeLink()
                removedLink = true
            }
            try recheck()
            if !shared { restoreLogin = try unregister() }
            if root.path == "/" { restoreHelper = try MountAuthorization.unregisterForRemoval(at: app) }
            try trash(app)
        } catch {
            if let current = try? entry(app), current.st_dev == original.st_dev, current.st_ino == original.st_ino {
                try? restoreHelper?()
                try? restoreLogin?()
                if removedLink, tool.status() == .available { try? tool.installLink() }
            }
            throw error
        }
        if !shared, try !hasOtherCopy() {
            try clearProfile()
            try clearPreferences()
        }
        return true
    }

    private func clearProfile() throws {
        try validateDirectories()
        let files = FileManager.default
        let profile = NigateProfile(arguments: [], applicationSupport: support.deletingLastPathComponent())
        let cache = library.appendingPathComponent("Caches/\(appId)")
        let state = library.appendingPathComponent("Saved Application State/\(appId).savedState")
        for url in [profile.settingsURL, profile.backgroundsDirectory, cache, state] where try entry(url) != nil {
            try files.removeItem(at: url)
        }
        // Leave unrelated files alone. Drop the lock file only after the app is in Trash.
        try files.removeItem(at: support.appendingPathComponent("instance.lock"))
        if rmdir(support.path) != 0, errno != ENOTEMPTY { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }
}
