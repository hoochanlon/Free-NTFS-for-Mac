import Foundation
import XCTest
@testable import Nigate

final class HelpPackagingTests: XCTestCase {
    private let fm = FileManager.default
    private let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private let pack = "cyberpunk2027"

    override func setUpWithError() throws {
        try fm.createDirectory(at: temporary, withIntermediateDirectories: false)
    }

    override func tearDownWithError() throws {
        try fm.removeItem(at: temporary)
    }

    // 使用发布时的同一脚本；测试只读源码，所有变动都在临时副本中进行。
    private func stage(_ source: URL, mode: String, missing: String? = nil) throws -> URL {
        let target = temporary.appendingPathComponent(UUID().uuidString)
        let script = try TestPaths.macOS.appendingPathComponent("Scripts/package-guide.swift")
        let process = Process()
        let errors = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = ["swift", script.path, source.path, target.path, mode]
            + (mode == "download" ? [temporary.path, "1.0.0"] : [])
        process.standardError = errors
        try process.run()
        let output = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        if let missing {
            XCTAssertNotEqual(process.terminationStatus, 0)
            XCTAssertTrue(output.contains(missing), output)
        } else {
            XCTAssertEqual(process.terminationStatus, 0, output)
        }
        return target
    }

    func testDisabledAndRemovedPackGiveIdenticalRegularGuides() throws {
        let source = try TestPaths.macOS.appendingPathComponent("Sources/Nigate/Resources/Help")
        let disabled = try stage(source, mode: "disabled")
        XCTAssertFalse(fm.fileExists(atPath: disabled.appendingPathComponent(pack).path))
        // 上一步产物就是一份没有特别篇目录的源手册。
        let absent = try stage(disabled, mode: "bundled")
        XCTAssertTrue(fm.contentsEqual(atPath: disabled.path, andPath: absent.path))
        for name in try fm.contentsOfDirectory(atPath: source.path) where name.hasPrefix("help.") || name == "images" {
            XCTAssertTrue(fm.contentsEqual(atPath: source.appendingPathComponent(name).path,
                                           andPath: absent.appendingPathComponent(name).path), name)
        }
    }

    func testEnabledPackKeepsAllTranslationsAndMedia() throws {
        let source = try TestPaths.macOS.appendingPathComponent("Sources/Nigate/Resources/Help")
        let included = try stage(source, mode: "true")
        let directory = source.appendingPathComponent(pack)
        let output = included.appendingPathComponent(pack)
        let present = fm.fileExists(atPath: directory.path)
        XCTAssertEqual(try helpSpecialPackExists(), present, "SwiftPM 可选资源与源码不一致")
        XCTAssertEqual(fm.fileExists(atPath: output.path), present)
        guard present else { return }
        // 即使媒体是由 Swift 选择而非正文直接引用，发布包也不能漏掉。
        for path in try fm.subpathsOfDirectory(atPath: directory.path) {
            let file = directory.appendingPathComponent(path)
            guard !file.lastPathComponent.hasPrefix("."), path != "media.txt",
                  try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { continue }
            XCTAssertTrue(fm.contentsEqual(atPath: file.path, andPath: output.appendingPathComponent(path).path), path)
        }
    }

    func testPartialPackFailsOnlyWhenEnabled() throws {
        let source = temporary.appendingPathComponent("Help")
        let directory = source.appendingPathComponent(pack)
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        try fm.createDirectory(at: source.appendingPathComponent("images"), withIntermediateDirectories: false)
        try Data("## Guide\n".utf8).write(to: source.appendingPathComponent("help.md"))
        _ = try stage(source, mode: "true", missing: "special.md")
        try Data("## Feature\n".utf8).write(to: directory.appendingPathComponent("special.md"))
        try Data("figures/missing file.jpg\n".utf8).write(to: directory.appendingPathComponent("media.txt"))
        _ = try stage(source, mode: "true", missing: "figures/missing file.jpg")
        let disabled = try stage(source, mode: "false")
        XCTAssertFalse(fm.fileExists(atPath: disabled.appendingPathComponent(pack).path))
    }

    func testDownloadPackRoundTripsThroughInstaller() throws {
        let source = try TestPaths.macOS.appendingPathComponent("Sources/Nigate/Resources/Help")
        let staged = try stage(source, mode: "download")
        let disabled = try stage(source, mode: "disabled")
        let zip = temporary.appendingPathComponent("Nigate-Cyberpunk2027-1.0.0.zip")
        let directory = source.appendingPathComponent(pack)
        guard fm.fileExists(atPath: directory.path) else {
            XCTAssertTrue(fm.contentsEqual(atPath: staged.path, andPath: disabled.path))
            XCTAssertFalse(fm.fileExists(atPath: zip.path))
            return
        }
        // 下载版比禁用版只多四张卡片字标，正文和其他素材必须留在独立包里。
        let preview = staged.appendingPathComponent(pack)
        let wordmarks = ["", "-zh-TW", "-ja", "-en"].map { "wordmarks/wordmark-2027\($0).svg" }
        XCTAssertEqual(Set(try fm.subpathsOfDirectory(atPath: preview.path)), Set(["wordmarks"] + wordmarks))
        for name in wordmarks {
            XCTAssertTrue(fm.contentsEqual(atPath: directory.appendingPathComponent(name).path,
                                           andPath: preview.appendingPathComponent(name).path), name)
        }
        try fm.removeItem(at: preview)
        XCTAssertTrue(fm.contentsEqual(atPath: staged.path, andPath: disabled.path))
        let store = GuidePackStore(root: temporary.appendingPathComponent("ContentPacks"))
        let index = zip.appendingPathExtension("hashes.json")
        let result = try store.install(zip: zip, version: "1.0.0", reference: .hashes(index))
        XCTAssertEqual(store.installed()?.version, result.version)
        for name in result.files {
            let url = try XCTUnwrap(result.resource(name))
            XCTAssertTrue(fm.contentsEqual(atPath: directory.appendingPathComponent(name).path, andPath: url.path), name)
        }
        XCTAssertNil(result.resource("../help.md"))
        XCTAssertNil(result.resource("manifest.json"))
        let previous = L10n.guideSource.value
        defer { L10n.guideSource.set(previous) }
        L10n.guideSource.set(.installed(result))
        for language in AppLanguage.allCases where language != .system {
            let markdown = L10n.helpMarkdown(locale: language.rawValue, includeSpecial: true)
            XCTAssertEqual(HelpMarkdownIndex.outline(in: HelpMarkdownParser.parse(markdown)).count, 8)
        }
        try store.remove()
        XCTAssertNil(store.installed())
    }

    func testGuideFallbackAndOptionalChapter() throws {
        let base = L10n.helpMarkdown(locale: nil, includeSpecial: false)
        let full = L10n.helpMarkdown(locale: nil, includeSpecial: true)
        XCTAssertTrue(L10n.helpMarkdown(locale: "unknown", includeSpecial: true) == full)
        XCTAssertEqual(HelpMarkdownIndex.outline(in: HelpMarkdownParser.parse(base)).count, 7)
        if try helpSpecialPackExists() {
            XCTAssertTrue(full.hasPrefix(base + "\n## "))
        } else {
            XCTAssertTrue(full == base)
        }
    }
}
