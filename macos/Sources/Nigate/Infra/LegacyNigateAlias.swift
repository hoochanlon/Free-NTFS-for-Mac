import Darwin
import Foundation

/// Migrate only the alias written by the old ninja installer. Never source the
/// user's shell configuration, run it with privileges, or change other aliases.
struct LegacyNigateAlias: Sendable {
    enum Status: Equatable, Sendable { case absent, detected, manual }

    private let file: URL

    init(file: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".zshrc")) {
        self.file = file
    }

    func status() -> Status {
        do {
            return try change() == nil ? .absent : .detected
        } catch {
            return .manual
        }
    }

    /// Only called for an explicit repair action. Re-read the file after any
    /// installation/authorization delay; never apply a previously displayed plan.
    @discardableResult
    func disable() throws -> Bool {
        guard let edit = try change() else { return false }
        let fm = FileManager.default
        let staging = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                 appropriateFor: file, create: true)
        defer { try? fm.removeItem(at: staging) }
        let replacement = staging.appendingPathComponent(file.lastPathComponent)
        guard fm.createFile(atPath: replacement.path, contents: edit.updated,
                            attributes: [.posixPermissions: NSNumber(value: edit.permissions)]) else {
            throw POSIXError(.EIO)
        }
        // Refuse to overwrite a concurrent edit or a newly substituted link.
        guard let current = try change(), current == edit else { throw POSIXError(.EBUSY) }
        _ = try fm.replaceItemAt(file, withItemAt: replacement)
        return true
    }

    private struct Edit: Equatable {
        let inode: ino_t
        let permissions: mode_t
        let original: Data
        let updated: Data
    }

    private func change() throws -> Edit? {
        let fd = open(file.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else {
            if errno == ENOENT { return nil }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & mode_t(S_IFMT) == mode_t(S_IFREG),
              info.st_nlink == 1, info.st_uid == getuid(), info.st_size <= 1_048_576 else {
            throw POSIXError(.EPERM)
        }
        let original = try handle.readToEnd() ?? Data()
        guard original.count == info.st_size, !original.contains(0),
              let text = String(data: original, encoding: .utf8) else { throw POSIXError(.EINVAL) }

        // Match a complete line, including matching quotes. In particular do not
        // comment out trailing shell commands. Keep indentation, CRLF and EOF intact.
        let alias = try NSRegularExpression(
            pattern: #"^([ \t]*)(alias[ \t]+nigate=(['"])bash[ \t]+nigate\.shortcut\3[ \t]*)$"#,
            options: .anchorsMatchLines
        )
        let range = NSRange(text.startIndex..., in: text)
        guard alias.firstMatch(in: text, range: range) != nil else { return nil }
        guard info.st_mode & 0o200 != 0, FileManager.default.isWritableFile(atPath: file.path) else {
            throw POSIXError(.EACCES)
        }
        let updated = alias.stringByReplacingMatches(in: text, range: range, withTemplate: "$1# $2")
        return Edit(inode: info.st_ino, permissions: info.st_mode & 0o777,
                    original: original, updated: Data(updated.utf8))
    }
}
