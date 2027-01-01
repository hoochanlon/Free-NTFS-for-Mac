import CryptoKit
import Foundation

/// 只接受本项目发布脚本生成的稳定版本、文件名和下载地址，不采用远端提供的任意 URL。
struct UpdateRelease: Sendable {
    let version: String
    let notes: String
    let comparison: ComparisonResult
    let package: UpdatePackage?

    private struct Release: Decodable {
        let tag_name: String
        let body: String?
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]

        struct Asset: Decodable {
            let name: String
            let state: String
            let size: Int64
            let digest: String?
        }
    }

    private static func numbers(_ version: String) throws -> [Int] {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { throw UpdateError.invalidRelease }
        var result = [Int]()
        for part in parts {
            guard let number = Int(part), number >= 0, String(number) == part else {
                throw UpdateError.invalidRelease
            }
            result.append(number)
        }
        return result + Array(repeating: 0, count: 3 - result.count)
    }

    init(data: Data, current: String, lite: Bool, publicKey: String) throws {
        guard let release = try? JSONDecoder().decode(Release.self, from: data),
              !release.draft, !release.prerelease else { throw UpdateError.invalidRelease }
        let tag = release.tag_name
        version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        let local = try Self.numbers(current)
        let remote = try Self.numbers(version)
        comparison = local == remote ? .orderedSame : (local.lexicographicallyPrecedes(remote) ? .orderedAscending : .orderedDescending)
        notes = (release.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        let name = (lite ? "Nigate-Lite" : "Nigate") + "-\(version).dmg"
        let uploaded = release.assets.filter { $0.state == "uploaded" }
        let matches = uploaded.filter { $0.name == name }
        guard comparison == .orderedAscending, matches.count == 1, let asset = matches.first,
              (1...2_147_483_648).contains(asset.size),
              let url = URL(string: "\(githubReleases)/download/\(tag)/\(name)") else {
            package = nil
            return
        }
        let hash = asset.digest?.lowercased()
        if let hash, !(hash.hasPrefix("sha256:") && hash.count == 71 && hash.dropFirst(7).allSatisfy(\.isHexDigit)) {
            package = nil
            return
        }
        let key: Data?
        if publicKey.isEmpty {
            guard hash != nil else { package = nil; return }
            key = nil
        } else {
            // 一旦构建时固定了公钥，任何版本均不得回退到仅核对同源摘要。
            let signatures = uploaded.filter { $0.name == name + ".sig" }
            guard signatures.count == 1, signatures.first?.size == 64,
                  let bytes = Data(base64Encoded: publicKey), bytes.count == 32 else {
                package = nil
                return
            }
            key = bytes
        }
        package = UpdatePackage(url: url, size: asset.size, sha256: hash.map { String($0.dropFirst(7)) }, publicKey: key)
    }
}

enum UpdateError: Error {
    case invalidRelease, verificationFailed
}

struct UpdatePackage: Sendable {
    let url: URL
    let size: Int64
    let sha256: String?
    let publicKey: Data?

    func verify(_ file: URL, signature: Data?) throws -> String {
        let digest = try Self.hash(file, expectedSize: size)
        if let sha256, sha256 != digest { throw UpdateError.verificationFailed }
        if let publicKey {
            // 与发布脚本保持一致：签名同时绑定版本、Full/Lite 和文件内容。
            let message = Data("\(url.lastPathComponent)\n\(digest)".utf8)
            guard let signature, signature.count == 64,
                  let key = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKey),
                  key.isValidSignature(signature, for: message) else { throw UpdateError.verificationFailed }
        } else if sha256 == nil {
            throw UpdateError.verificationFailed
        }
        return digest
    }

    static func hash(_ file: URL, expectedSize: Int64) throws -> String {
        let values = try file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true, values.fileSize == Int(expectedSize) else {
            throw UpdateError.verificationFailed
        }
        let input = try FileHandle(forReadingFrom: file)
        defer { try? input.close() }
        var hash = SHA256()
        while let block = try input.read(upToCount: 1024 * 1024), !block.isEmpty {
            try Task.checkCancellation()
            hash.update(data: block)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
