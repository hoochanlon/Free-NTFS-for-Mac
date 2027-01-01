import AppKit
import CryptoKit
import SwiftUI
import XCTest
@testable import Nigate

final class UpdateReleaseTests: XCTestCase {
    @MainActor
    func testLogoHoldChecksOnceBeforeMouseUp() async throws {
        _ = NSApplication.shared
        let model = AppModel(settings: AppSettings()) { _ in }
        var checks = 0
        let title = NigateTitle { checks += 1 }
            .updatePopover(model.updates, at: .title)
            .environmentObject(model)
            .padding(.leading, 78)
            .frame(width: 400, height: 44, alignment: .leading)
        let host = NSHostingView(rootView: title)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 44),
                              styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        window.contentView = host
        window.orderFront(nil)
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(100))
        host.layoutSubtreeIfNeeded()
        // fullSizeContentView 的 bounds 包含隐藏标题栏，使用窗口内容区定位图标中心。
        let center = NSPoint(x: 78 + 11, y: window.contentLayoutRect.midY)
        let parent = try XCTUnwrap(host.superview)
        let logo = try XCTUnwrap(host.hitTest(parent.convert(center, from: nil)))
        XCTAssertFalse(logo.mouseDownCanMoveWindow)
        XCTAssertTrue(logo.acceptsFirstMouse(for: nil))
        func send(_ type: NSEvent.EventType, offset: CGFloat = 0) throws {
            let point = NSPoint(x: center.x + offset, y: center.y)
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1
            )))
        }
        try send(.leftMouseDown)
        try send(.leftMouseUp)
        try await Task.sleep(for: .seconds(3.8))
        XCTAssertEqual(checks, 0, "短按松开后不能延迟触发")

        try send(.leftMouseDown)
        try send(.leftMouseDragged, offset: 30)
        try await Task.sleep(for: .seconds(3.8))
        XCTAssertEqual(checks, 0, "拖离图标后不能触发")
        try send(.leftMouseUp, offset: 30)

        try send(.leftMouseDown)
        try await Task.sleep(for: .seconds(2.2))
        XCTAssertEqual(checks, 0, "渐变开始时不能提前触发")
        try await Task.sleep(for: .seconds(1.7))
        XCTAssertEqual(checks, 1, "长按到时必须直接触发，无需松开")
        try send(.leftMouseUp)
        XCTAssertEqual(checks, 1, "松开不能重复检查")
    }

    private let bytes = Data("Nigate test data".utf8)
    private let fullName = "Nigate-6.10.0.dmg"
    private let liteName = "Nigate-Lite-6.10.0.dmg"

    private var digest: String {
        SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
    }

    private func release(tag: String = "v6.10.0", current: String = "6.9.9", lite: Bool = false,
                         assets: [String] = [], key: String = "", includeDigest: Bool = true) throws -> UpdateRelease {
        let items = assets.map { item -> [String: Any] in
            var asset: [String: Any] = ["name": item, "state": "uploaded", "size": item.hasSuffix(".sig") ? 64 : bytes.count]
            if includeDigest { asset["digest"] = "sha256:\(digest)" }
            return asset
        }
        let json: [String: Any] = ["tag_name": tag, "body": "Notes", "draft": false, "prerelease": false, "assets": items]
        return try UpdateRelease(data: JSONSerialization.data(withJSONObject: json), current: current, lite: lite, publicKey: key)
    }

    func testNumericVersionOrderAndRejectMalformedTags() throws {
        XCTAssertEqual(try release().comparison, .orderedAscending)
        XCTAssertEqual(try release(tag: "6.10", current: "6.10.0").comparison, .orderedSame)
        let older = try release(current: "7.0", assets: [fullName])
        XCTAssertEqual(older.comparison, .orderedDescending)
        XCTAssertNil(older.package)
        for tag in ["", "v", "vv6.10.0", "6..1", "6.3-rc", "../6", "6.1.2.3"] {
            XCTAssertThrowsError(try release(tag: tag))
        }
    }

    func testOnlyExactEditionAndVerifiableAssetAreOffered() throws {
        let assets = [liteName, fullName, fullName + ".sig"]
        let full = try release(assets: assets)
        XCTAssertEqual(full.notes, "Notes")
        XCTAssertEqual(full.package?.url.absoluteString, githubReleases + "/download/v6.10.0/" + fullName)
        XCTAssertEqual(try release(lite: true, assets: assets).package?.url.lastPathComponent, liteName)
        XCTAssertNil(try release(lite: true, assets: [fullName]).package)
        XCTAssertNil(try release(assets: [fullName, fullName]).package)
        XCTAssertNil(try release(assets: [fullName], includeDigest: false).package)
    }

    func testRequirePinnedSignatureAndBindItToEdition() throws {
        let privateKey = Curve25519.Signing.PrivateKey()
        let key = privateKey.publicKey.rawRepresentation.base64EncodedString()
        let assets = [fullName, fullName + ".sig", liteName, liteName + ".sig"]
        XCTAssertNil(try release(assets: [fullName], key: key).package)
        XCTAssertNil(try release(assets: assets, key: "bad").package)
        let signature = try privateKey.signature(for: Data("\(fullName)\n\(digest)".utf8))
        let full = try XCTUnwrap(release(assets: assets, key: key, includeDigest: false).package)
        let lite = try XCTUnwrap(release(lite: true, assets: assets, key: key).package)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try bytes.write(to: file)
        XCTAssertEqual(try full.verify(file, signature: signature), digest)
        XCTAssertThrowsError(try lite.verify(file, signature: signature))
        XCTAssertThrowsError(try full.verify(file, signature: nil))
        try Data(repeating: 0, count: bytes.count).write(to: file)
        XCTAssertThrowsError(try full.verify(file, signature: signature))
    }

    private final class MockImage: URLProtocol, @unchecked Sendable {
        static let signingKey = Curve25519.Signing.PrivateKey()

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func startLoading() {
            var data = Data("Nigate test data".utf8)
            if let url = request.url, url.pathExtension == "sig" {
                let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                let message = Data("\(url.deletingPathExtension().lastPathComponent)\n\(digest)".utf8)
                do { data = try Self.signingKey.signature(for: message) }
                catch { client?.urlProtocol(self, didFailWithError: error); return }
            }
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil,
                                           headerFields: ["Content-Length": String(data.count)])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        }
        override func stopLoading() {}
    }

    @MainActor
    func testSignedDownloadRejectsWrongKeyEvenWithCorrectDigest() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockImage.self]
        let assets = [liteName, liteName + ".sig"]
        let wrongKey = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        let invalid = try XCTUnwrap(release(lite: true, assets: assets, key: wrongKey).package)
        do {
            _ = try await UpdateService.download(invalid, configuration: configuration, directory: folder,
                                                 progress: { _ in }, verifying: {})
            XCTFail("摘要正确也不能跳过签名验证")
        } catch UpdateError.verificationFailed {}
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)

        let key = MockImage.signingKey.publicKey.rawRepresentation.base64EncodedString()
        let valid = try XCTUnwrap(release(lite: true, assets: assets, key: key).package)
        let result = try await UpdateService.download(valid, configuration: configuration, directory: folder,
                                                      progress: { _ in }, verifying: {})
        XCTAssertEqual(result.file.lastPathComponent, liteName)
        try await result.revalidate()
    }

    @MainActor
    func testDownloadPreservesExistingFileAndDetectsReplacementBeforeOpen() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = folder.appendingPathComponent(fullName)
        try Data("existing".utf8).write(to: original)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockImage.self]
        let package = try XCTUnwrap(release(assets: [fullName]).package)
        var verified = false
        let result = try await UpdateService.download(package, configuration: configuration, directory: folder,
                                                      progress: { _ in }, verifying: { verified = true })
        XCTAssertTrue(verified)
        XCTAssertEqual(try Data(contentsOf: original), Data("existing".utf8))
        XCTAssertEqual(result.file.lastPathComponent, "Nigate-6.10.0 (1).dmg")
        XCTAssertEqual(try Data(contentsOf: result.file), bytes)
        XCTAssertNotNil(try result.file.resourceValues(forKeys: [.quarantinePropertiesKey]).quarantineProperties)
        try await result.revalidate()
        try Data(repeating: 1, count: bytes.count).write(to: result.file)
        do {
            try await result.revalidate()
            XCTFail("打开前必须拒绝被替换的文件")
        } catch UpdateError.verificationFailed {}
    }

    @MainActor
    func testCancellationAndDigestFailureDoNotPublishDMG() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockImage.self]
        let package = try XCTUnwrap(release(assets: [fullName]).package)
        let cancelled = Task { @MainActor in
            try await UpdateService.download(package, configuration: configuration, directory: folder,
                                             progress: { _ in }, verifying: {})
        }
        cancelled.cancel()
        do {
            _ = try await cancelled.value
            XCTFail("取消后不得保存安装包")
        } catch is CancellationError {}
        let invalid = UpdatePackage(url: package.url, size: package.size,
                                    sha256: String(repeating: "0", count: 64), publicKey: nil)
        do {
            _ = try await UpdateService.download(invalid, configuration: configuration, directory: folder,
                                                 progress: { _ in }, verifying: {})
            XCTFail("摘要不符的文件不得进入下载目录")
        } catch UpdateError.verificationFailed {}
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    func testDigestOnlyAndSizeMismatch() throws {
        let package = try XCTUnwrap(release(assets: [fullName]).package)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try bytes.write(to: file)
        XCTAssertEqual(try package.verify(file, signature: nil), digest)
        try Data(repeating: 1, count: bytes.count).write(to: file)
        XCTAssertThrowsError(try package.verify(file, signature: nil))
        try Data().write(to: file)
        XCTAssertThrowsError(try package.verify(file, signature: nil))
    }
}
