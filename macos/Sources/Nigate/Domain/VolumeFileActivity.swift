import CoreServices
import Foundation

/// NTFS 可把小文件直接放进文件记录，创建或删除时卷的可用空间不一定会变。
enum VolumeFileActivity {
    private static let ignoredTrees: Set<Substring> = [
        ".Spotlight-V100", ".fseventsd", ".TemporaryItems", ".DocumentRevisions-V100",
        ".AppleDouble", "$RECYCLE.BIN", "System Volume Information"
    ]
    private static let ignoredNames: Set<Substring> = [
        ".DS_Store", ".localized", ".VolumeIcon.icns", "desktop.ini", "Thumbs.db"
    ]
    private static let trashNames: Set<Substring> = [".Trashes", ".Trash"]
    private static let removed = FSEventStreamEventFlags(kFSEventStreamEventFlagItemRemoved)
    private static let written = FSEventStreamEventFlags(
        kFSEventStreamEventFlagItemCreated | kFSEventStreamEventFlagItemModified |
        kFSEventStreamEventFlagItemRenamed
    )
    private static let remountEvents = FSEventStreamEventFlags(
        kFSEventStreamEventFlagRootChanged | kFSEventStreamEventFlagMount | kFSEventStreamEventFlagUnmount
    )
    private static let streamEvents = remountEvents | FSEventStreamEventFlags(
        kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagHistoryDone
    )

    static func isRemount(_ flags: FSEventStreamEventFlags) -> Bool {
        flags & remountEvents != 0
    }

    // 监视器已经匹配了挂载点。按事件中的名字判断，不跟随链接，也不要求被移走的文件仍存在。
    private static func trackedParts(volumeRoot: String, path: String) -> [Substring]? {
        let prefix = volumeRoot.hasSuffix("/") ? volumeRoot : volumeRoot + "/"
        guard prefix != "/", path.hasPrefix(prefix) else { return nil }
        let parts = path.dropFirst(prefix.count).split(separator: "/")
        guard let name = parts.last, !ignoredNames.contains(name), !name.hasPrefix("._"),
              !parts.contains(".."), !parts.contains(where: ignoredTrees.contains) else { return nil }
        return parts
    }

    // 忽略的逐文件事件不能再通过目录对比上报，只有目录级通知才需要补采样。
    static func needsListing(volumeRoot: String, path: String, flags: FSEventStreamEventFlags) -> Bool {
        guard flags & streamEvents == 0 else { return false }
        if path == volumeRoot || path == volumeRoot + "/" { return true }
        guard flags & (written | removed) == 0,
              let first = trackedParts(volumeRoot: volumeRoot, path: path)?.first else { return false }
        return !trashNames.contains(first)
    }

    static func kind(volumeRoot: String, path: String, flags: FSEventStreamEventFlags) -> DiskActivityKind? {
        guard flags & streamEvents == 0, flags & (written | removed) != 0,
              let parts = trackedParts(volumeRoot: volumeRoot, path: path),
              let first = parts.first, let name = parts.last else { return nil }

        // Finder 移到废纸篓是同卷重命名；忽略废纸篓和用户目录本身的初始化。
        if trashNames.contains(first) {
            let depth = first == ".Trashes" ? 2 : 1
            return parts.count > depth ? .deleting : nil
        }
        // 覆盖时系统可能把移除旧文件和写入新文件合并成同一条通知。
        if flags & written != 0 || isTransientCopyName(name) { return .generalActivity }
        return .deleting
    }

    static func isUserEntry(_ name: String) -> Bool {
        let value = Substring(name)
        return !ignoredNames.contains(value) && !ignoredTrees.contains(value)
            && !trashNames.contains(value) && !name.hasPrefix("._") && name != ".." && name != "."
    }

    static func diff(previous: Set<String>?, next: Set<String>) -> DiskActivityKind? {
        guard let previous else { return nil }
        if next.subtracting(previous).contains(where: isUserEntry) { return .generalActivity }
        let missing = previous.subtracting(next).filter(isUserEntry)
        guard !missing.isEmpty else { return nil }
        return missing.allSatisfy(isTransientCopyName) ? .generalActivity : .deleting
    }

    // 同一批内，临时名和目标名可能分别收到移除和创建。只合并同一目录，
    // 以免源目录的重命名盖过废纸篓或其他目录中真正的删除。
    struct Batch {
        private var directories: [String: DiskActivityKind] = [:]

        mutating func note(_ kind: DiskActivityKind, in directory: String) {
            guard kind != .idle, directories[directory] != .generalActivity else { return }
            directories[directory] = kind
        }

        var kind: DiskActivityKind { DiskActivity.merge(Array(directories.values)) }
    }

    /// 复制覆盖常先卸旧名再出现新名，两次通知可能隔开几十毫秒。短窗口内写入盖过删除。
    struct Pulse: Equatable {
        static let settle: TimeInterval = 0.08
        private var kind: DiskActivityKind = .idle

        mutating func note(_ next: DiskActivityKind) {
            guard next != .idle else { return }
            if kind == .generalActivity || next == .generalActivity {
                kind = .generalActivity
            } else {
                kind = next
            }
        }

        mutating func take() -> DiskActivityKind {
            defer { kind = .idle }
            return kind
        }
    }

    private static func isTransientCopyName(_ name: some StringProtocol) -> Bool {
        let lower = name.lowercased()
        if name.hasPrefix("."), name.dropFirst().contains(".") { return true }
        return lower.contains(".sb-") || lower.hasSuffix(".tmp") || lower.hasSuffix(".temp")
            || lower.hasSuffix(".partial") || lower.hasSuffix(".download")
            || lower.hasSuffix(".crdownload") || name.hasSuffix("~")
    }
}
