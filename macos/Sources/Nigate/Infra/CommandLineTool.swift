import Darwin
import Foundation

/// The link itself is the source of truth, including after an app update.
struct CommandLineTool: Sendable {
    enum Status: Equatable, Sendable {
        case available, installed, conflict, unavailable
    }

    private let bundleURL: URL
    private let root: URL
    private let launcher: URL
    private let link: URL

    init(bundleURL: URL = Bundle.main.bundleURL, root: URL = URL(fileURLWithPath: "/")) {
        self.bundleURL = bundleURL
        self.root = root
        launcher = bundleURL.appendingPathComponent("Contents/Resources/bin/nigate")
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
              (try? fileType(launcher)) == mode_t(S_IFREG),
              FileManager.default.isExecutableFile(atPath: launcher.path) else { return .unavailable }
        do {
            for directory in [local, bin] {
                if let type = try fileType(directory), type != mode_t(S_IFDIR) { return .conflict }
            }
            guard let type = try fileType(link) else { return .available }
            guard type == mode_t(S_IFLNK),
                  try FileManager.default.destinationOfSymbolicLink(atPath: link.path) == launcher.path
            else { return .conflict }
            return .installed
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
        let key = "commandLineTool.didCheckFirstLaunch"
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
        switch status() {
        case .installed: return
        case .conflict, .unavailable: throw POSIXError(.EEXIST)
        case .available: break
        }

        do {
            try createLink()
        } catch let error as POSIXError where error.code == .EACCES || error.code == .EPERM {
            // Never elevate for alternate roots (including test fixtures).
            guard root.path == "/", status() == .available else { throw error }
            try await Task.detached(priority: .userInitiated) {
                try Self.authorizeInstall(target: launcher.path)
            }.value
        }
        guard status() == .installed else { throw POSIXError(.EIO) }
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
        process.arguments = ["-e", script, target, install]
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
