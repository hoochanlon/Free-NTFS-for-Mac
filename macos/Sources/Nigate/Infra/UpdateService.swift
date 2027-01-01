import CoreServices
import Foundation

struct DownloadedUpdate: Sendable {
    let file: URL
    let size: Int64
    let digest: String

    // 用户可能已移动、替换或删除下载目录里的文件。
    func revalidate() async throws {
        guard try UpdatePackage.hash(file, expectedSize: size) == digest else { throw UpdateError.verificationFailed }
    }
}

/// 只切换安装包及其签名的传输路径。版本、文件名、大小和摘要始终由官方发布信息确定。
enum UpdateDownloadSource: Sendable {
    case github, ghProxy

    func assetURL(for package: UpdatePackage) throws -> URL {
        guard package.url.absoluteString.hasPrefix(githubReleases + "/download/") else {
            throw UpdateError.invalidRelease
        }
        switch self {
        case .github: return package.url
        case .ghProxy:
            guard let url = URL(string: "https://gh-proxy.com/" + package.url.absoluteString) else {
                throw UpdateError.invalidRelease
            }
            return url
        }
    }
}

enum UpdateService {
    static func latest(current: String, lite: Bool, publicKey: String) async throws -> UpdateRelease {
        let api = URL(string: "https://api.github.com/repos/hoochanlon/Free-NTFS-for-Mac/releases/latest")!
        var request = URLRequest(url: api, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, response.url == api else {
            throw URLError(.badServerResponse)
        }
        return try UpdateRelease(data: data, current: current, lite: lite, publicKey: publicKey)
    }

    /// 检查更新时只查找本地安装包，不创建下载目录，也不请求 DMG。
    static func existingDownload(_ package: UpdatePackage, source: UpdateDownloadSource = .github,
                                 configuration: URLSessionConfiguration = .ephemeral,
                                 directory: URL? = nil) async throws -> DownloadedUpdate? {
        try Task.checkCancellation()
        let downloads = try directory ?? FileManager.default.url(for: .downloadsDirectory, in: .userDomainMask,
                                                                 appropriateFor: nil, create: false)
        let files = candidates(for: package, in: downloads)
        guard !files.isEmpty else { return nil }
        let assetURL = try source.assetURL(for: package)
        let signature = try await signature(for: package, assetURL: assetURL, configuration: configuration)
        return try verifiedDownload(package, among: files, signature: signature)
    }

    private static func candidates(for package: UpdatePackage, in directory: URL) -> [URL] {
        let name = package.url.lastPathComponent
        let stem = package.url.deletingPathExtension().lastPathComponent
        // 原件优先。用户可能删掉了部分副本，不能在遇到第一个空号时停止查找。
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        let copies = names.filter {
            $0.hasPrefix(stem) && $0.dropFirst(stem.count).wholeMatch(of: /[ ]\([1-9][0-9]*\)\.dmg/) != nil
        }.sorted { $0.compare($1, options: .numeric) == .orderedAscending }
        let original = directory.appendingPathComponent(name, isDirectory: false)
        var files = FileManager.default.fileExists(atPath: original.path) ? [original] : []
        files += copies.map { directory.appendingPathComponent($0, isDirectory: false) }
        return files
    }

    private static func verifiedDownload(_ package: UpdatePackage, among files: [URL],
                                         signature: Data?) throws -> DownloadedUpdate? {
        for file in files {
            try Task.checkCancellation()
            // 与新下载的文件使用相同的大小、摘要和签名校验；不修改未通过校验的文件。
            guard let digest = try? package.verify(file, signature: signature) else { continue }
            try Task.checkCancellation()
            return DownloadedUpdate(file: file, size: package.size, digest: digest)
        }
        try Task.checkCancellation()
        return nil
    }

    private static func signature(for package: UpdatePackage, assetURL: URL,
                                  configuration: URLSessionConfiguration) async throws -> Data? {
        guard package.publicKey != nil else { return nil }
        let session = URLSession(configuration: configuration, delegate: UpdateSignatureDelegate(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(from: assetURL.appendingPathExtension("sig"))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.verificationFailed }
        // 即便响应未声明长度，也只接收一个 Ed25519 签名。
        var data = Data()
        for try await byte in bytes {
            guard data.count < 64 else { throw UpdateError.verificationFailed }
            data.append(byte)
        }
        guard data.count == 64 else { throw UpdateError.verificationFailed }
        return data
    }

    static func download(_ package: UpdatePackage, source: UpdateDownloadSource = .github,
                         configuration: URLSessionConfiguration = .ephemeral, directory: URL? = nil,
                         progress: @escaping @MainActor @Sendable (Int64) -> Void,
                         verifying: @MainActor @Sendable () -> Void) async throws -> DownloadedUpdate {
        try Task.checkCancellation()
        let manager = FileManager.default
        let downloads = try directory ?? manager.url(for: .downloadsDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let assetURL = try source.assetURL(for: package)
        let signature = try await signature(for: package, assetURL: assetURL, configuration: configuration)
        // 从检查更新到用户点击下载之间，安装包也可能已经由其他途径下载完成。
        if let existing = try verifiedDownload(package, among: candidates(for: package, in: downloads), signature: signature) {
            return existing
        }

        let temporary = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: temporary, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? manager.removeItem(at: temporary) }
        let staged = temporary.appendingPathComponent("update.part")
        let (events, continuation) = AsyncThrowingStream<Int64, Error>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let delegate = UpdateTransfer(destination: staged, size: package.size, continuation: continuation)
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }

        try Task.checkCancellation()
        session.downloadTask(with: assetURL).resume()
        var lastPercent: Int64 = -1
        for try await received in events {
            let percent = received * 100 / package.size
            if percent != lastPercent {
                lastPercent = percent
                await progress(received)
            }
        }
        try Task.checkCancellation()
        await verifying()
        let digest = try package.verify(staged, signature: signature)
        try Task.checkCancellation()

        // 保留 macOS 下载来源与安全检查。完成验证前不向「下载」目录发布任何文件。
        try (staged as NSURL).setResourceValue([
            kLSQuarantineTypeKey as String: kLSQuarantineTypeWebDownload as String,
            kLSQuarantineDataURLKey as String: assetURL,
            kLSQuarantineOriginURLKey as String: URL(string: githubReleases)!
        ] as [String: Any], forKey: .quarantinePropertiesKey)
        // 网络传输期间，浏览器或另一个实例也可能已经保存了相同的安装包。
        if let existing = try verifiedDownload(package, among: candidates(for: package, in: downloads), signature: signature) {
            return existing
        }
        let original = downloads.appendingPathComponent(package.url.lastPathComponent)
        var destination = original
        var suffix = 1
        while manager.fileExists(atPath: destination.path) {
            destination = downloads.appendingPathComponent("\(original.deletingPathExtension().lastPathComponent) (\(suffix)).dmg")
            suffix += 1
        }
        try manager.moveItem(at: staged, to: destination)
        return DownloadedUpdate(file: destination, size: package.size, digest: digest)
    }
}

private final class UpdateSignatureDelegate: NSObject, URLSessionTaskDelegate {
    static func allowedRedirect(_ request: URLRequest) -> URLRequest? {
        let host = request.url?.host?.lowercased() ?? ""
        let allowed = request.url?.scheme == "https" && (host == "github.com" || host.hasSuffix(".githubusercontent.com"))
        return allowed ? request : nil
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(Self.allowedRedirect(request))
    }
}

/// URLSession 回调结束后系统会移除临时文件，必须在 didFinishDownloadingTo 中同步接管。
private final class UpdateTransfer: NSObject, URLSessionDownloadDelegate {
    let destination: URL
    let size: Int64
    let continuation: AsyncThrowingStream<Int64, Error>.Continuation

    init(destination: URL, size: Int64, continuation: AsyncThrowingStream<Int64, Error>.Continuation) {
        self.destination = destination
        self.size = size
        self.continuation = continuation
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(UpdateSignatureDelegate.allowedRedirect(request))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesWritten <= size else {
            continuation.finish(throwing: UpdateError.verificationFailed)
            downloadTask.cancel()
            return
        }
        continuation.yield(totalBytesWritten)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        do {
            guard (downloadTask.response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            try FileManager.default.moveItem(at: location, to: destination)
            continuation.finish()
        } catch {
            continuation.finish(throwing: error)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error, task is URLSessionDownloadTask { continuation.finish(throwing: error) }
    }
}
