import Foundation

/// 没有发布公钥时，只信任本次构建的内容；不读取用户 ZIP 附带的校验表。
enum GuidePackReference: Sendable {
    case hashes(URL)
    case source(URL, version: String)

    @MainActor static var standard: Self? {
        if NigateBuildConfig.isSwiftPM {
            guard let help = Bundle.module.url(forResource: "Help", withExtension: nil),
                  let version = NigateBuildConfig.swiftPMFlags?["Cyberpunk2027Version"] as? String else { return nil }
            return .source(help.appendingPathComponent("cyberpunk2027"), version: version)
        }
        return Bundle.main.url(forResource: "Cyberpunk2027Hashes", withExtension: "json").map(Self.hashes)
    }

    func verify(_ pack: InstalledGuidePack, files: Set<String>) throws {
        let invalid = UpdateError.verificationFailed
        switch self {
        case .hashes(let index):
            let hashes = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: index))
            guard Set(hashes.keys) == files else { throw invalid }
            for (name, expected) in hashes {
                let file = pack.directory.appendingPathComponent(name)
                guard let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                      try UpdatePackage.hash(file, expectedSize: Int64(size)) == expected else { throw invalid }
            }
        case let .source(source, version):
            // swift run 没有打包脚本生成的摘要表和 manifest，直接对照 SwiftPM 资源及配置版本。
            guard pack.version == version else { throw invalid }
            for name in files where name != "manifest.json" {
                try Task.checkCancellation()
                guard FileManager.default.contentsEqual(atPath: source.appendingPathComponent(name).path,
                                                       andPath: pack.directory.appendingPathComponent(name).path)
                else { throw invalid }
            }
        }
    }
}

enum LocalGuidePackError: Error { case signature, untrusted }

extension GuidePackStore {
    // 先把外部文件限量复制到私有目录，确保验签和解压始终读取同一份数据。
    func installLocal(_ file: URL, version: String, publicKey: String, reference: GuidePackReference?,
                      installing: @MainActor @Sendable () throws -> Void) async throws -> (InstalledGuidePack, Int64) {
        let scoped = file.startAccessingSecurityScopedResource()
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: folder) }
        let zip = folder.appendingPathComponent(file.lastPathComponent)
        let size = try snapshot(file, to: zip)
        if publicKey.isEmpty {
            guard reference != nil else { throw LocalGuidePackError.untrusted }
        } else {
            let sig = file.appendingPathExtension("sig")
            guard let key = Data(base64Encoded: publicKey), key.count == 32,
                  let info = try? sig.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
                  info.isRegularFile == true, info.isSymbolicLink == false, info.fileSize == 64,
                  let input = try? FileHandle(forReadingFrom: sig) else { throw LocalGuidePackError.signature }
            defer { try? input.close() }
            let package = UpdatePackage(url: zip, size: size, sha256: nil, publicKey: key)
            do { _ = try package.verify(zip, signature: input.read(upToCount: 65)) }
            catch { throw LocalGuidePackError.signature }
        }
        try await installing()
        let pack = try install(zip: zip, version: version, reference: publicKey.isEmpty ? reference : nil)
        return (pack, size)
    }

    private func snapshot(_ file: URL, to target: URL) throws -> Int64 {
        let info = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard info.isRegularFile == true, info.isSymbolicLink == false, let size = info.fileSize,
              (1...GuidePackRelease.maximumSize).contains(Int64(size)) else { throw UpdateError.verificationFailed }
        let input = try FileHandle(forReadingFrom: file)
        defer { try? input.close() }
        try Data().write(to: target, options: .withoutOverwriting)
        let output = try FileHandle(forWritingTo: target)
        defer { try? output.close() }
        var copied = 0
        while let chunk = try input.read(upToCount: 1024 * 1024), !chunk.isEmpty {
            try Task.checkCancellation()
            copied += chunk.count
            guard copied <= size else { throw UpdateError.verificationFailed }
            try output.write(contentsOf: chunk)
        }
        guard copied == size else { throw UpdateError.verificationFailed }
        return Int64(copied)
    }
}
