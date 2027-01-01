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

    static func download(_ package: UpdatePackage,
                         configuration: URLSessionConfiguration = .ephemeral, directory: URL? = nil,
                         progress: @escaping @MainActor @Sendable (Int64) -> Void,
                         verifying: @MainActor @Sendable () -> Void) async throws -> DownloadedUpdate {
        let manager = FileManager.default
        let temporary = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: temporary, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? manager.removeItem(at: temporary) }
        let staged = temporary.appendingPathComponent("update.part")
        let (events, continuation) = AsyncThrowingStream<Int64, Error>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let delegate = UpdateTransfer(destination: staged, size: package.size, continuation: continuation)
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }

        var signature: Data?
        if package.publicKey != nil {
            let (bytes, response) = try await session.bytes(from: package.url.appendingPathExtension("sig"))
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.verificationFailed }
            // 即便响应未声明长度，也只接收一个 Ed25519 签名。
            var data = Data()
            for try await byte in bytes {
                guard data.count < 64 else { throw UpdateError.verificationFailed }
                data.append(byte)
            }
            guard data.count == 64 else { throw UpdateError.verificationFailed }
            signature = data
        }
        try Task.checkCancellation()
        session.downloadTask(with: package.url).resume()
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
            kLSQuarantineDataURLKey as String: package.url,
            kLSQuarantineOriginURLKey as String: URL(string: githubReleases)!
        ] as [String: Any], forKey: .quarantinePropertiesKey)
        let downloads = try directory ?? manager.url(for: .downloadsDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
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
        let host = request.url?.host?.lowercased() ?? ""
        let allowed = request.url?.scheme == "https" && (host == "github.com" || host.hasSuffix(".githubusercontent.com"))
        completionHandler(allowed ? request : nil)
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
