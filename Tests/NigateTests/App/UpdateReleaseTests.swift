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
            .updatePanelSource()
            .updatePanelOverlay(model.updates)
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

    @MainActor
    func testCheckUpdatesClosesAboutEvenWhenCheckAlreadyRunning() async {
        _ = NSApplication.shared
        let model = AppModel(settings: AppSettings()) { _ in }
        model.aboutOpen = true
        model.isCheckingUpdates = true
        await model.checkUpdates()
        XCTAssertFalse(model.aboutOpen)
        XCTAssertTrue(model.isCheckingUpdates)
    }

    func testUpdatePanelStaysInsideItsHost() {
        let main = CGSize(width: 900, height: 680)
        let title = CGRect(x: 78, y: 12, width: 210, height: 22)
        for compact in [false, true] {
            let below = UpdatePanelLayout.area(in: main, source: title, compact: compact)
            XCTAssertTrue(CGRect(origin: .zero, size: main).contains(below))
            XCTAssertGreaterThan(below.minY, title.maxY)
            XCTAssertGreaterThan(below.minX, 0)

            let centered = CGRect(x: 345, y: 12, width: 210, height: 22)
            let panel = UpdatePanelLayout.area(in: main, source: centered, compact: compact)
            XCTAssertEqual(panel.midX, centered.midX)

            let small = CGSize(width: 350, height: 270)
            let edge = CGRect(x: 290, y: 12, width: 45, height: 30)
            let limited = UpdatePanelLayout.area(in: small, source: edge, compact: compact)
            XCTAssertTrue(CGRect(origin: .zero, size: small).contains(limited))
            XCTAssertGreaterThan(limited.height, 200)
        }
    }

    @MainActor
    func testOnlyLongNotesNeedAVisibleScrollBar() async throws {
        _ = NSApplication.shared
        let model = AppModel(settings: AppSettings()) { _ in }
        let folder = try downloadsFolder()
        let notes = (1...60).map { "- Update item \($0)" }.joined(separator: "\n")
        let long = try release(assets: [fullName], notes: notes)
        _ = await model.updates.check(inApp: true, directory: folder) { long }
        model.updates.isPanelPresented = true
        let root = Text("Nigate").updatePanelSource()
            .frame(width: 800, height: 600, alignment: .topLeading)
            .updatePanelOverlay(model.updates).environmentObject(model)
        let host = NSHostingView(rootView: root)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        window.contentView = host
        window.orderFront(nil)
        defer { window.close() }
        func scrollView(in view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView, !scroll.isHiddenOrHasHiddenAncestor { return scroll }
            for child in view.subviews {
                if let scroll = scrollView(in: child) { return scroll }
            }
            return nil
        }
        try await Task.sleep(for: .milliseconds(100))
        host.layoutSubtreeIfNeeded()
        let scroll = try XCTUnwrap(scrollView(in: host))
        XCTAssertTrue(scroll.hasVerticalScroller)
        XCTAssertEqual(scroll.scrollerStyle, .legacy)
        XCTAssertFalse(scroll.autohidesScrollers)
        XCTAssertGreaterThan(scroll.contentSize.height, 80)
        XCTAssertLessThan(scroll.contentSize.height, 320, "安装包操作应留在滚动区域外")
        let document = try XCTUnwrap(scroll.documentView)
        XCTAssertGreaterThan(document.frame.height, scroll.contentSize.height)
        document.scrollToVisible(NSRect(x: 0, y: document.bounds.maxY - 1, width: 1, height: 1))
        XCTAssertGreaterThan(scroll.documentVisibleRect.minY, 0)

        let short = try release(assets: [fullName])
        _ = await model.updates.check(inApp: true, directory: folder) { short }
        try await Task.sleep(for: .milliseconds(100))
        host.layoutSubtreeIfNeeded()
        XCTAssertNil(scrollView(in: host))
    }

    func testReleaseNotesFormatHeadingsListsAndInlineStyles() throws {
        let blocks = UpdateReleaseNotes.blocks("""
        ### What’s new since v6.2.3

        - **In-app updates:** Download the `DMG`.
        - **Guide improvements:** Select *multiple* paragraphs.
          The selection stays intact.

        1. [Read more](https://github.com/)
        2. [Local file](file:///tmp/installer)
        """)
        XCTAssertEqual(blocks.map(\.marker), [nil, "•", "•", "1.", "2."])
        let title = try XCTUnwrap(blocks.first)
        XCTAssertEqual(title.heading, 3)
        XCTAssertEqual(String(title.text.characters), "What’s new since v6.2.3")
        let first = try XCTUnwrap(blocks.dropFirst().first?.text)
        XCTAssertEqual(String(first.characters), "In-app updates: Download the DMG.")
        XCTAssertTrue(first.runs.first?.inlinePresentationIntent?.contains(.stronglyEmphasized) == true)
        XCTAssertTrue(first.runs.contains { $0.inlinePresentationIntent?.contains(.code) == true })
        let second = try XCTUnwrap(blocks.dropFirst(2).first?.text)
        XCTAssertTrue(second.runs.contains { $0.inlinePresentationIntent?.contains(.emphasized) == true })
        XCTAssertTrue(String(second.characters).hasSuffix("The selection stays intact."))
        XCTAssertEqual(blocks.dropFirst(3).first?.text.link?.host, "github.com")
        XCTAssertNil(blocks.last?.text.link)
    }

    private let bytes = Data("Nigate test data".utf8)
    private let fullName = "Nigate-6.10.0.dmg"
    private let liteName = "Nigate-Lite-6.10.0.dmg"

    private var digest: String {
        SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
    }

    private func release(tag: String = "v6.10.0", current: String = "6.9.9", lite: Bool = false,
                         assets: [String] = [], key: String = "", includeDigest: Bool = true,
                         notes: String = "Notes") throws -> UpdateRelease {
        let items = assets.map { item -> [String: Any] in
            var asset: [String: Any] = ["name": item, "state": "uploaded", "size": item.hasSuffix(".sig") ? 64 : bytes.count]
            if includeDigest { asset["digest"] = "sha256:\(digest)" }
            return asset
        }
        let json: [String: Any] = ["tag_name": tag, "body": notes, "draft": false, "prerelease": false, "assets": items]
        return try UpdateRelease(data: JSONSerialization.data(withJSONObject: json), current: current, lite: lite, publicKey: key)
    }

    func testInstallationCommandMatchesDownloadedEdition() throws {
        let names = [fullName, liteName]
        let full = try XCTUnwrap(release(assets: names).package)
        let lite = try XCTUnwrap(release(lite: true, assets: names).package)
        XCTAssertEqual(full.installationCommand, "xattr -cr /Applications/Nigate.app")
        XCTAssertEqual(lite.installationCommand, "xattr -cr /Applications/Nigate-Lite.app")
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

    private class MockImage: URLProtocol, @unchecked Sendable {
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

    private final class ProxyImage: MockImage, @unchecked Sendable {
        override func startLoading() {
            let base = "https://gh-proxy.com/\(githubReleases)/download/v6.10.0/Nigate-Lite-6.10.0.dmg"
            XCTAssertTrue([base, base + ".sig"].contains(request.url?.absoluteString ?? ""))
            super.startLoading()
        }
    }

    @MainActor
    func testProxyRoutesBothAssetsAndPreservesVerification() async throws {
        let folder = try downloadsFolder()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ProxyImage.self]
        let key = MockImage.signingKey.publicKey.rawRepresentation.base64EncodedString()
        let assets = [liteName, liteName + ".sig"]
        let package = try XCTUnwrap(release(lite: true, assets: assets, key: key).package)
        XCTAssertEqual(try UpdateDownloadSource.github.assetURL(for: package), package.url)
        let invalid = UpdatePackage(url: package.url, size: package.size,
                                    sha256: String(repeating: "0", count: 64), publicKey: package.publicKey)
        do {
            _ = try await UpdateService.download(invalid, source: .ghProxy, configuration: configuration,
                                                 directory: folder, progress: { _ in }, verifying: {})
            XCTFail("镜像不得覆盖 GitHub 发布的文件摘要")
        } catch UpdateError.verificationFailed {}
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
        let result = try await UpdateService.download(package, source: .ghProxy, configuration: configuration,
                                                      directory: folder, progress: { _ in }, verifying: {})
        XCTAssertEqual(result.file.lastPathComponent, liteName)
        XCTAssertEqual(result.digest, digest)
        configuration.protocolClasses = [RejectDMGRequest.self, ProxyImage.self]
        let existing = try await UpdateService.existingDownload(package, source: .ghProxy,
                                                                configuration: configuration, directory: folder)
        XCTAssertEqual(existing?.file, result.file)
        configuration.protocolClasses = [RejectDMGRequest.self, MockImage.self]
        let reused = try await UpdateService.download(package, source: .github, configuration: configuration,
                                                      directory: folder, progress: { _ in XCTFail() }, verifying: {})
        XCTAssertEqual(reused.file, result.file)
    }

    @MainActor
    func testSourceSwitchRestartsOnlyActiveDownload() async throws {
        let folder = try downloadsFolder()
        let latest = try release(assets: [fullName])
        let updates = AppUpdates()
        _ = await updates.check(inApp: true, directory: folder) { latest }
        XCTAssertEqual(updates.downloadSource, .github)
        updates.selectSource(.ghProxy)
        XCTAssertFalse(updates.busy)
        XCTAssertEqual(updates.downloadSource, .ghProxy)
        // 不让出主线程，在传输任务实际发出请求前完成切换与取消。
        updates.download()
        updates.selectSource(.github)
        XCTAssertEqual(updates.downloadSource, .github)
        guard case .downloading(0) = updates.phase else { return XCTFail("切换后应从零开始") }
        updates.cancel()
        try bytes.write(to: folder.appendingPathComponent(fullName))
        _ = await updates.check(inApp: true, directory: folder) { latest }
        updates.selectSource(.ghProxy)
        XCTAssertTrue(updates.isReady)
        XCTAssertEqual(updates.downloadSource, .github)
    }

    private final class RejectDMGRequest: URLProtocol, @unchecked Sendable {
        override class func canInit(with request: URLRequest) -> Bool { request.url?.pathExtension == "dmg" }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func startLoading() {
            XCTFail("已有完整安装包时不能再次请求 DMG")
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
        }
        override func stopLoading() {}
    }

    private func downloadsFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    @MainActor
    func testUpdateCheckRestoresReadyAndRejectsReplacedOrDeletedFiles() async throws {
        let folder = try downloadsFolder()
        let latest = try release(assets: [fullName])
        let original = folder.appendingPathComponent(fullName)
        let copy = folder.appendingPathComponent("Nigate-6.10.0 (3).dmg")
        try bytes.write(to: original)
        try bytes.write(to: copy)
        let updates = AppUpdates()
        let notice = await updates.check(inApp: true, directory: folder) { latest }
        XCTAssertFalse(notice.isError)
        XCTAssertEqual(updates.readyFile, original)
        updates.download()
        XCTAssertEqual(updates.readyFile, original)

        try Data(repeating: 1, count: bytes.count).write(to: original)
        _ = await updates.check(inApp: true, directory: folder) { latest }
        XCTAssertEqual(updates.readyFile, copy, "原文件同大小但摘要不符，且副本编号不连续")
        _ = await updates.check(inApp: false, directory: folder) { latest }
        XCTAssertFalse(updates.isReady, "浏览器更新模式不应进入安装包就绪状态")

        try FileManager.default.removeItem(at: copy)
        for name in [liteName, "Nigate-6.9.9.dmg", "Nigate-6.10.0 (1).dmg.part", "Nigate-6.10.0 (test).dmg"] {
            try bytes.write(to: folder.appendingPathComponent(name))
        }
        try FileManager.default.createSymbolicLink(at: copy, withDestinationURL: folder.appendingPathComponent(liteName))
        _ = await updates.check(inApp: true, directory: folder) { latest }
        guard case .checked = updates.phase else { return XCTFail("其他版本、非安装包和符号链接均不可复用") }
        XCTAssertNotNil(updates.release?.package)
    }

    @MainActor
    func testDownloadReusesNumberedCopyWithoutDMGRequest() async throws {
        let folder = try downloadsFolder()
        let package = try XCTUnwrap(release(assets: [fullName]).package)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RejectDMGRequest.self]
        let before = try await UpdateService.existingDownload(package, configuration: configuration, directory: folder)
        XCTAssertNil(before)
        // 检查更新后、点击下载前才出现文件。即使原文件不存在也应识别编号副本。
        let copy = folder.appendingPathComponent("Nigate-6.10.0 (2).dmg")
        try bytes.write(to: copy)
        let result = try await UpdateService.download(package, configuration: configuration, directory: folder,
                                                      progress: { _ in XCTFail("不应开始传输") }, verifying: {})
        XCTAssertEqual(result.file, copy)
        try await result.revalidate()
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [copy.lastPathComponent])
    }

    @MainActor
    func testSignedReuseRequiresValidSignatureAndDoesNotRequestDMG() async throws {
        let folder = try downloadsFolder()
        let file = folder.appendingPathComponent(liteName)
        try bytes.write(to: file)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RejectDMGRequest.self, MockImage.self]
        let assets = [liteName, liteName + ".sig"]
        let wrongKey = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        let invalid = try XCTUnwrap(release(lite: true, assets: assets, key: wrongKey).package)
        let rejected = try await UpdateService.existingDownload(invalid, configuration: configuration, directory: folder)
        XCTAssertNil(rejected, "摘要正确也不能跳过发布签名")
        let key = MockImage.signingKey.publicKey.rawRepresentation.base64EncodedString()
        let valid = try XCTUnwrap(release(lite: true, assets: assets, key: key, includeDigest: false).package)
        let result = try await UpdateService.download(valid, configuration: configuration, directory: folder,
                                                      progress: { _ in XCTFail("不应开始传输") }, verifying: {})
        XCTAssertEqual(result.file, file)
        XCTAssertEqual(result.digest, digest)
    }

    @MainActor
    func testDownloadReusesFileThatAppearsDuringTransfer() async throws {
        let folder = try downloadsFolder()
        let original = folder.appendingPathComponent(fullName)
        let data = bytes
        let package = try XCTUnwrap(release(assets: [fullName]).package)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockImage.self]
        let result = try await UpdateService.download(package, configuration: configuration, directory: folder,
                                                      progress: { _ in }, verifying: {
            do { try data.write(to: original) } catch { XCTFail("\(error)") }
        })
        XCTAssertEqual(result.file, original)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [fullName])
    }

    @MainActor
    func testSignedDownloadRejectsWrongKeyEvenWithCorrectDigest() async throws {
        let folder = try downloadsFolder()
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
        let folder = try downloadsFolder()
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
        let folder = try downloadsFolder()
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
