import Foundation

enum GuidePackMode: String {
    case bundled, download, disabled

    static func resolve(_ flags: [String: Any]) -> Self {
        if let mode = flags["Cyberpunk2027Mode"] {
            return Self(rawValue: mode as? String ?? "") ?? .disabled
        }
        if let bundled = flags["IncludeCyberpunk2027"] as? Bool { return bundled ? .bundled : .disabled }
        return .download
    }
}

struct GuidePackRelease: Sendable {
    let version: String
    let package: UpdatePackage

    // 固定标签，不依赖最新的应用版本。GitHub 原站提供大小和摘要，代理只传输附件。
    static let tag = "cyberpunk2027"
    static let maximumSize: Int64 = 128 * 1024 * 1024

    private static let prefix = "Nigate-Cyberpunk2027-"

    static func version(of filename: String) -> String? {
        guard filename.hasPrefix(prefix), filename.hasSuffix(".zip") else { return nil }
        let version = String(filename.dropFirst(prefix.count).dropLast(4))
        return validVersion(version) ? version : nil
    }

    static func validVersion(_ value: String) -> Bool {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 3 && parts.allSatisfy { part in
            guard let n = Int(part) else { return false }
            return n >= 0 && String(n) == part
        }
    }

    static func latest(publicKey: String, configuration: URLSessionConfiguration = .ephemeral) async throws -> Self {
        let url = URL(string: "https://api.github.com/repos/hoochanlon/Free-NTFS-for-Mac/releases/tags/\(tag)")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(for: request)
        if (response as? HTTPURLResponse)?.statusCode == 404 { throw UpdateError.invalidRelease }
        guard (response as? HTTPURLResponse)?.statusCode == 200, response.url == url else {
            throw URLError(.badServerResponse)
        }
        return try Self(data: data, publicKey: publicKey)
    }

    init(data: Data, publicKey: String) throws {
        guard let release = try? JSONDecoder().decode(UpdateRelease.Release.self, from: data),
              release.tag_name == Self.tag, !release.draft else { throw UpdateError.invalidRelease }
        let assets = release.assets.filter { $0.state == "uploaded" }
        let versions = assets.compactMap { Self.version(of: $0.name) }
        guard let latest = versions.max(by: { $0.compare($1, options: .numeric) == .orderedAscending }) else {
            throw UpdateError.invalidRelease
        }
        version = latest
        let name = Self.prefix + latest + ".zip"
        let matches = assets.filter { $0.name == name }
        guard matches.count == 1, let asset = matches.first, (1...Self.maximumSize).contains(asset.size),
              let url = URL(string: "\(githubReleases)/download/\(Self.tag)/\(name)"),
              let digest = asset.digest?.lowercased(), digest.wholeMatch(of: /sha256:[0-9a-f]{64}/) != nil
        else { throw UpdateError.verificationFailed }
        var key: Data?
        if !publicKey.isEmpty {
            let signatures = assets.filter { $0.name == name + ".sig" }
            guard signatures.count == 1, signatures.first?.size == 64,
                  let bytes = Data(base64Encoded: publicKey), bytes.count == 32 else {
                throw UpdateError.verificationFailed
            }
            key = bytes
        }
        package = UpdatePackage(url: url, size: asset.size, sha256: String(digest.dropFirst(7)), publicKey: key)
    }
}
