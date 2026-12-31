import Darwin
import Foundation

/// The link itself is the source of truth, including after an app update.
struct CommandLineTool: Sendable {
    enum Status: Equatable, Sendable {
        case available, installed, stale, conflict, unavailable
    }

    static let appNames = ["Nigate.app", "Nigate-Lite.app"]
    private static let launcherPath = "Contents/Resources/bin/nigate"
    private static let firstLaunchKey = "commandLineTool.didCheckFirstLaunch"

    /// 设置页在普通权限失败后先展示说明，只有用户继续才重试并允许系统验证。
    struct AuthorizationRequired: Error {}

    private let allowAuthorization: Bool
    private let bundleURL: URL
    private let root: URL
    private let launcher: URL
    private let link: URL

    init(bundleURL: URL = Bundle.main.bundleURL, root: URL = URL(fileURLWithPath: "/"), allowAuthorization: Bool = true) {
        self.allowAuthorization = allowAuthorization
        self.bundleURL = bundleURL
        self.root = root
        launcher = bundleURL.appendingPathComponent(Self.launcherPath)
        link = root.appendingPathComponent("usr/local/bin/nigate")
    }

    private var bin: URL { link.deletingLastPathComponent() }
    private var local: URL { bin.deletingLastPathComponent() }

    // Unlike fileExists, lstat distinguishes a dangling symlink from a free path.
    private func fileType(_ url: URL) throws -> mode_t? {
        var info = stat()
        if lstat(url.path, &info) == 0 { return info.st_mode & mode_t(S_IFMT) }
        if errno == ENOENT { return nil }
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }

    func status() -> Status {
        guard bundleURL.pathExtension.lowercased() == "app",
              bundleURL.deletingLastPathComponent().path == root.appendingPathComponent("Applications").path,
              (try? fileType(bundleURL)) == mode_t(S_IFDIR),
              (try? fileType(launcher)) == mode_t(S_IFREG),
              FileManager.default.isExecutableFile(atPath: launcher.path) else { return .unavailable }
        do {
            for directory in [local, bin] {
                if let type = try fileType(directory), type != mode_t(S_IFDIR) { return .conflict }
            }
            guard let type = try fileType(link) else { return .available }
            guard type == mode_t(S_IFLNK) else { return .conflict }
            let target = try FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            if target == launcher.path { return .installed }
            // Missing permissions or an incomplete installation are not proof of removal.
            for name in Self.appNames {
                let app = root.appendingPathComponent("Applications/\(name)")
                if target == app.appendingPathComponent(Self.launcherPath).path,
                   try fileType(app) == nil { return .stale }
            }
            return .conflict
        } catch {
            return .conflict
        }
    }

    enum FirstLaunchResult: Equatable {
        case skipped, installed, needsAuthorization
    }

    /// Remember the attempt, not the installation state. Don't prompt again after a
    /// refusal or recreate a removed link. A development/DMG launch doesn't count.
    @MainActor
    func installOnFirstLaunch(defaults: UserDefaults = .standard) -> FirstLaunchResult {
        let key = Self.firstLaunchKey
        guard !defaults.bool(forKey: key) else { return .skipped }
        let current = status()
        guard current != .unavailable else { return .skipped }
        defaults.set(true, forKey: key)
        guard current == .available else { return current == .installed ? .installed : .skipped }

        // Never fall through to the privileged installer without a user action.
        do {
            try createLink()
            return status() == .installed ? .installed : .skipped
        } catch let error as POSIXError where error.code == .EACCES || error.code == .EPERM {
            return status() == .available ? .needsAuthorization : .skipped
        } catch {
            return .skipped
        }
    }

    private func createLink() throws {
        for directory in [local, bin] {
            if mkdir(directory.path, 0o755) != 0, errno != EEXIST {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
            guard try fileType(directory) == mode_t(S_IFDIR) else { throw POSIXError(.ENOTDIR) }
        }
        // symlink is exclusive: never replace an entry created since the status check.
        guard symlink(launcher.path, link.path) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    /// Only called after an explicit user action.
    func install() async throws {
        try await Task.detached(priority: .userInitiated) { try installLink() }.value
    }

    /// Also used to restore an existing link if moving the application to Trash fails.
    func installLink() throws {
        switch status() {
        case .installed: return
        case .stale, .conflict, .unavailable: throw POSIXError(.EEXIST)
        case .available: break
        }

        do {
            try createLink()
        } catch let error as POSIXError where error.code == .EACCES || error.code == .EPERM {
            guard status() == .available else { throw error }
            guard allowAuthorization else { throw AuthorizationRequired() }
            // Only the real installation may ask macOS for authorization.
            guard root.path == "/" else { throw error }
            try Self.authorizeInstall(target: launcher.path)
        }
        guard status() == .installed else { throw POSIXError(.EIO) }
    }

    /// Only uninstall the current launcher's exact link, never another edition's.
    func uninstall() throws {
        if status() != .available { try removeLink() }
        // A CLI invocation can precede the first GUI launch on this account.
        if root.path == "/" { UserDefaults.standard.set(true, forKey: Self.firstLaunchKey) }
    }

    /// Removing the app must not opt another installation out of its first launch.
    func removeLink() throws {
        try changeLink(repair: false)
    }

    func repairLink() throws {
        try changeLink(repair: true)
    }

    private func changeLink(repair: Bool) throws {
        let required: Status = repair ? .stale : .installed
        guard status() == required else { throw POSIXError(.EEXIST) }
        if unlink(link.path) == 0 {
            if repair { try createLink() }
        } else {
            let code = errno
            guard code == EACCES || code == EPERM, status() == required else {
                throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
            }
            guard allowAuthorization else { throw AuthorizationRequired() }
            guard root.path == "/" else { throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO) }
            // After authorization the link and the old app may both have changed.
            let check = #"""
            set -e
            [ ! -L /usr/local ] && [ ! -L /usr/local/bin ] || exit 1
            cd /usr/local/bin
            [ -L nigate ] || exit 1
            old=$(/usr/bin/readlink -n nigate && printf .)
            old=${old%.}
            """#
            let replace = #"""
            case "$old" in
                /Applications/Nigate.app/Contents/Resources/bin/nigate|/Applications/Nigate-Lite.app/Contents/Resources/bin/nigate) ;;
                *) exit 1 ;;
            esac
            app=${old%/Contents/Resources/bin/nigate}
            [ ! -e "$app" ] && [ ! -L "$app" ] && [ -x "$target" ] || exit 1
            /bin/rm nigate
            /bin/ln -sh "$target" nigate
            """#
            let remove = #"[ "$old" = "$target" ] && /bin/rm nigate"#
            try Self.authorize(target: launcher.path, command: check + "\n" + (repair ? replace : remove))
        }
        guard status() == (repair ? .installed : .available) else { throw POSIXError(.EIO) }
    }

    /// Ask macOS for authorization only on permission errors. No password enters the app.
    private static func authorizeInstall(target: String) throws {
        // Recheck the path after the system prompt. The only variable path is
        // passed as data, quoted by AppleScript, never evaluated as code.
        let install = #"""
        set -e
        [ ! -L /usr/local ] && [ ! -L /usr/local/bin ] || exit 1
        /bin/mkdir -p /usr/local/bin
        cd /usr/local/bin
        [ ! -e nigate ] && [ ! -L nigate ] || exit 1
        /bin/ln -sh "$target" nigate
        """#
        try authorize(target: target, command: install)
    }

    private static func authorize(target: String, command: String) throws {
        let script = """
        on run argv
            set cmd to "target=" & quoted form of (item 1 of argv) & "; " & (item 2 of argv)
            try
                do shell script cmd with administrator privileges
            on error number -128
                return "cancelled"
            end try
            return "done"
        end run
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script, target, command]
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let result = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        if result == "cancelled" { throw CancellationError() }
        guard process.terminationStatus == 0, result == "done" else { throw POSIXError(.EACCES) }
    }
}
