import CryptoKit
import Foundation
import XCTest
import ZIPFoundation
@testable import Nigate

private enum PackFixture {
    static let file = "figures/test image.jpg"
    static let key = Curve25519.Signing.PrivateKey()
    static let name = "Nigate-Cyberpunk2027-1.10.0.zip"
    static let zip = try! makeZip()
    static let digest = SHA256.hash(data: zip).map { String(format: "%02x", $0) }.joined()
    static let publicKey = key.publicKey.rawRepresentation.base64EncodedString()

    static func makeZip(version: String = "1.10.0", extra: String? = nil, omit: String? = nil,
                        link: Bool = false) throws -> Data {
        let archive = try Archive(data: Data(), accessMode: .create)
        func add(_ path: String, _ content: String, type: Entry.EntryType = .file) throws {
            guard path != omit else { return }
            let bytes = Data(content.utf8)
            try archive.addEntry(with: path, type: type, uncompressedSize: Int64(bytes.count)) { pos, count in
                bytes.subdata(in: Int(pos)..<min(bytes.count, Int(pos) + count))
            }
        }
        try add("manifest.json", #"{"id":"cyberpunk2027","version":"\#(version)","formatVersion":1}"#)
        try add("media.txt", file)
        try add(file, "test", type: link ? .symlink : .file)
        for language in AppLanguage.allCases {
            let name = language == .system ? "special.md" : "special.\(language.rawValue).md"
            try add(name, "## Chapter \(language.rawValue) \(version)")
        }
        if let extra { try add(extra, "extra") }
        return try XCTUnwrap(archive.data)
    }

    static func release(tag: String = "cyberpunk2027", size: Int = zip.count,
                        hash: String = digest, signed: Bool = true) -> Data {
        let signature = signed ? ", {\"name\":\"\(name).sig\",\"state\":\"uploaded\",\"size\":64}" : ""
        return Data("""
        {"tag_name":"\(tag)","draft":false,"prerelease":true,"assets":[
          {"name":"Nigate-Cyberpunk2027-1.9.0.zip","state":"uploaded","size":256},
          {"name":"\(name)","state":"uploaded","size":\(size),"digest":"sha256:\(hash)"}\(signature)
        ]}
        """.utf8)
    }
}

// 只返回内存内的合成文档，不访问网络或用户目录。GitHub 提供元数据，代理传输 ZIP 和签名。
private final class PackProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let url = request.url!
        let data: Data
        switch url.host {
        case "api.github.com" where url.path.hasSuffix("/releases/tags/cyberpunk2027"):
            data = PackFixture.release()
        case "gh-proxy.com" where url.lastPathComponent == PackFixture.name + ".sig":
            let message = Data("\(PackFixture.name)\n\(PackFixture.digest)".utf8)
            data = try! PackFixture.key.signature(for: message)
        case "gh-proxy.com" where url.lastPathComponent == PackFixture.name:
            data = PackFixture.zip
        default:
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                                       headerFields: ["Content-Length": String(data.count)])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}

final class GuidePackTests: XCTestCase {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: root.path) { try FileManager.default.removeItem(at: root) }
    }

    func testConfigurationPrecedence() {
        XCTAssertEqual(GuidePackMode.resolve([:]), .download)
        XCTAssertEqual(GuidePackMode.resolve(["IncludeCyberpunk2027": true]), .bundled)
        XCTAssertEqual(GuidePackMode.resolve(["IncludeCyberpunk2027": false]), .disabled)
        XCTAssertEqual(GuidePackMode.resolve(["Cyberpunk2027Mode": "download", "IncludeCyberpunk2027": true]), .download)
        XCTAssertEqual(GuidePackMode.resolve(["Cyberpunk2027Mode": "invalid"]), .disabled)
    }

    func testPinnedReleaseSelectsNewestAndRequiresTrustedMetadata() throws {
        let release = try GuidePackRelease(data: PackFixture.release(), publicKey: PackFixture.publicKey)
        XCTAssertEqual(release.version, "1.10.0")
        XCTAssertEqual(release.package.url.absoluteString, "\(githubReleases)/download/cyberpunk2027/\(PackFixture.name)")
        XCTAssertThrowsError(try GuidePackRelease(data: PackFixture.release(tag: "v6.3.3"), publicKey: ""))
        XCTAssertThrowsError(try GuidePackRelease(data: PackFixture.release(size: 0), publicKey: ""))
        XCTAssertThrowsError(try GuidePackRelease(data: PackFixture.release(size: 200_000_000), publicKey: ""))
        XCTAssertThrowsError(try GuidePackRelease(data: PackFixture.release(hash: ""), publicKey: ""))
        let unsigned = PackFixture.release(signed: false)
        XCTAssertThrowsError(try GuidePackRelease(data: unsigned, publicKey: PackFixture.publicKey))
        XCTAssertNoThrow(try GuidePackRelease(data: unsigned, publicKey: ""))
    }

    func testFailedReplacementPreservesInstalledVersionAndCleansStaging() throws {
        let store = GuidePackStore(root: root.appendingPathComponent("ContentPacks"))
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let zip = root.appendingPathComponent("pack.zip")
        try PackFixture.makeZip(version: "1.9.0").write(to: zip)
        let old = try store.install(zip: zip, version: "1.9.0")
        let chapter = try XCTUnwrap(old.resource("special.md"))
        for invalid in try [PackFixture.makeZip(extra: "figures/../outside.jpg"),
                            PackFixture.makeZip(extra: "figures/unlisted.jpg"),
                            PackFixture.makeZip(extra: "figures/script.sh"),
                            PackFixture.makeZip(omit: "special.ja.md"),
                            PackFixture.makeZip(omit: PackFixture.file),
                            PackFixture.makeZip(link: true),
                            PackFixture.makeZip(version: "0.0.1")] {
            try invalid.write(to: zip)
            XCTAssertThrowsError(try store.install(zip: zip, version: "1.10.0"))
            XCTAssertEqual(store.installed()?.version, "1.9.0")
            XCTAssertTrue(try String(contentsOf: chapter, encoding: .utf8).hasSuffix("1.9.0"))
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: store.root.path), ["cyberpunk2027"])
        }
        try PackFixture.zip.write(to: zip)
        _ = try store.install(zip: zip, version: "1.10.0")
        XCTAssertEqual(store.installed()?.version, "1.10.0")
        XCTAssertTrue(try String(contentsOf: chapter, encoding: .utf8).hasSuffix("1.10.0"))
        try FileManager.default.removeItem(at: chapter)
        XCTAssertNil(store.installed())
    }

    @MainActor
    func testCancelRetrySignedDownloadReadOfflineAndRemove() async throws {
        let previous = L10n.guideSource.value
        defer { L10n.guideSource.set(previous) }
        let store = GuidePackStore(root: root)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [PackProtocol.self]
        let pack = HelpContentPack(store: store, configuration: configuration, publicKey: PackFixture.publicKey)
        func waitForTransfer() async throws {
            for _ in 0..<500 where pack.busy { try await Task.sleep(for: .milliseconds(10)) }
            XCTAssertFalse(pack.busy)
        }
        XCTAssertTrue(pack.showsCard)
        pack.start()
        pack.cancel()
        try await waitForTransfer()
        XCTAssertEqual(pack.phase, .idle)
        XCTAssertNil(store.installed())
        pack.start()
        try await waitForTransfer()
        guard case .failed = pack.phase else { return XCTFail("Expected mock GitHub asset failure") }
        pack.source = .ghProxy
        pack.start()
        try await waitForTransfer()
        XCTAssertEqual(pack.phase, .ready)
        XCTAssertTrue(pack.showsCard)
        pack.read()
        XCTAssertFalse(pack.showsCard)
        XCTAssertEqual(pack.revision, 1)
        XCTAssertTrue(L10n.helpMarkdown(locale: "ja", includeSpecial: true).hasSuffix("## Chapter ja 1.10.0"))
        pack.start(checkOnly: true)
        try await waitForTransfer()
        XCTAssertEqual(pack.phase, .current)
        let reopened = HelpContentPack(store: store)
        XCTAssertFalse(reopened.showsCard)
        XCTAssertEqual(reopened.installed?.version, "1.10.0")
        reopened.remove()
        XCTAssertTrue(reopened.showsCard)
        XCTAssertNil(L10n.resource("Help/cyberpunk2027/special.md"))
        XCTAssertNil(store.installed())
    }
}
