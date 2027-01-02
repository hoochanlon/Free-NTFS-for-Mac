import Foundation
import ZIPFoundation

struct InstalledGuidePack: Sendable {
    let directory: URL
    let version: String
    let size: Int64
    let files: Set<String>

    func resource(_ name: String) -> URL? {
        guard files.contains(name) else { return nil }
        let url = directory.appendingPathComponent(name)
        guard url.resolvingSymlinksInPath().path.hasPrefix(directory.resolvingSymlinksInPath().path + "/") else { return nil }
        return url
    }
}

struct GuidePackStore: Sendable {
    private struct Manifest: Decodable {
        let id: String
        let version: String
        let formatVersion: Int
    }

    let root: URL
    private var directory: URL { root.appendingPathComponent("cyberpunk2027", isDirectory: true) }
    static let standard = Self(root: NigateProfile.current.contentPacksDirectory)
    private static let chapters = Set(AppLanguage.allCases.map { language in
        language == .system ? "special.md" : "special.\(language.rawValue).md"
    })
    private static let metadata: Set<String> = ["manifest.json", "media.txt"]
    private static let limit = 256 * 1024 * 1024

    private static func media(_ path: String) -> Bool {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard (2...8).contains(parts.count), path.utf8.count < 1024,
              !path.contains("\\"), !path.contains(":"), !path.contains("\0"),
              parts.allSatisfy({ !$0.isEmpty && !$0.hasPrefix(".") }) else { return false }
        let ext = (path as NSString).pathExtension
        switch parts[0] {
        case "figures": return ["jpg", "gif", "png", "webp"].contains(ext)
        case "videos": return ext == "mp4" || ext == "jpg"
        case "music": return ext == "mp3"
        case "lyrics": return ext == "lrc"
        case "ratings", "wordmarks": return ext == "svg"
        default: return false
        }
    }

    // 安装及下次启动共用同一检查。只向阅读器提供通过校验且列在白名单中的路径。
    func installed() -> InstalledGuidePack? { try? inspect(directory) }

    private func inspect(_ folder: URL) throws -> InstalledGuidePack {
        let invalid = UpdateError.verificationFailed
        let base = folder.resolvingSymlinksInPath().path
        guard base == root.resolvingSymlinksInPath().appendingPathComponent(folder.lastPathComponent).path else { throw invalid }
        var size: Int64 = 0
        func check(_ path: String, limit: Int) throws -> URL {
            let url = folder.appendingPathComponent(path)
            let info = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey])
            guard info.isRegularFile == true, info.isSymbolicLink == false,
                  let bytes = info.fileSize, (1...limit).contains(bytes),
                  url.resolvingSymlinksInPath().path.hasPrefix(base + "/") else { throw invalid }
            size += Int64(bytes)
            guard size <= Self.limit else { throw invalid }
            return url
        }
        let data = try Data(contentsOf: check("manifest.json", limit: 4096))
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        guard manifest.id == "cyberpunk2027", manifest.formatVersion == 1,
              GuidePackRelease.validVersion(manifest.version) else { throw invalid }
        let list = try String(contentsOf: check("media.txt", limit: 256 * 1024), encoding: .utf8)
        let media = Set(list.split(whereSeparator: \.isNewline).map(String.init))
        guard (1...1000).contains(media.count), media.allSatisfy(Self.media) else { throw invalid }
        for path in media { _ = try check(path, limit: Self.limit) }
        for path in Self.chapters {
            let url = try check(path, limit: 2 * 1024 * 1024)
            guard try String(contentsOf: url, encoding: .utf8).hasPrefix("## ") else { throw invalid }
        }
        return InstalledGuidePack(directory: folder, version: manifest.version, size: size,
                                  files: media.union(Self.chapters))
    }

    func remove() throws {
        if FileManager.default.fileExists(atPath: directory.path) { try FileManager.default.removeItem(at: directory) }
    }

    // 不使用整包解压：只写普通数据，忽略归档权限并同时限制实际解压字节数。
    func install(zip: URL, version: String, reference: GuidePackReference? = nil) throws -> InstalledGuidePack {
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let staging = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: staging, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: staging) }
        let invalid = UpdateError.verificationFailed
        let archive = try Archive(url: zip, accessMode: .read)
        var files = Set<String>()
        var remaining = Self.limit
        for entry in archive {
            try Task.checkCancellation()
            let name = entry.path
            guard entry.type == .file, files.count < 1024, files.insert(name).inserted,
                  Self.metadata.contains(name) || Self.chapters.contains(name) || Self.media(name),
                  entry.uncompressedSize > 0, entry.uncompressedSize <= remaining else { throw invalid }
            var bytes = Data()
            let crc = try archive.extract(entry) { chunk in
                try Task.checkCancellation()
                guard bytes.count + chunk.count <= entry.uncompressedSize else { throw invalid }
                bytes.append(chunk)
            }
            guard bytes.count == entry.uncompressedSize, crc == entry.checksum else { throw invalid }
            remaining -= bytes.count
            let url = staging.appendingPathComponent(name)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try bytes.write(to: url, options: .withoutOverwriting)
        }
        guard let pack = try? inspect(staging), pack.version == version,
              pack.files.union(Self.metadata) == files else { throw invalid }
        try reference?.verify(pack, files: files)
        try Task.checkCancellation()
        // 同一卷内交换目录，失败保留旧版，成功后 defer 删除旧内容。
        if fm.fileExists(atPath: directory.path) {
            guard renamex_np(staging.path, directory.path, UInt32(RENAME_SWAP)) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
        } else {
            try fm.moveItem(at: staging, to: directory)
        }
        // staging 成功后已经移走或变成了旧版目录，阅读器必须使用最终路径。
        return InstalledGuidePack(directory: directory, version: pack.version, size: pack.size, files: pack.files)
    }
}
