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
    private func stage(_ source: URL, enabled: Bool, missing: String? = nil) throws -> URL {
        let target = temporary.appendingPathComponent(UUID().uuidString)
        let script = try TestPaths.macOS.appendingPathComponent("Scripts/package-guide.swift")
        let process = Process()
        let errors = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = ["swift", script.path, source.path, target.path, String(enabled)]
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
        let disabled = try stage(source, enabled: false)
        XCTAssertFalse(fm.fileExists(atPath: disabled.appendingPathComponent(pack).path))
        // 上一步产物就是一份没有特别篇目录的源手册。
        let absent = try stage(disabled, enabled: true)
        XCTAssertTrue(fm.contentsEqual(atPath: disabled.path, andPath: absent.path))
        for name in try fm.contentsOfDirectory(atPath: source.path) where name.hasPrefix("help.") || name == "images" {
            XCTAssertTrue(fm.contentsEqual(atPath: source.appendingPathComponent(name).path,
                                           andPath: absent.appendingPathComponent(name).path), name)
        }
    }

    func testEnabledPackKeepsAllTranslationsAndMedia() throws {
        let source = try TestPaths.macOS.appendingPathComponent("Sources/Nigate/Resources/Help")
        let included = try stage(source, enabled: true)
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
        _ = try stage(source, enabled: true, missing: "special.md")
        try Data("## Feature\n".utf8).write(to: directory.appendingPathComponent("special.md"))
        try Data("figures/missing file.jpg\n".utf8).write(to: directory.appendingPathComponent("media.txt"))
        _ = try stage(source, enabled: true, missing: "figures/missing file.jpg")
        let disabled = try stage(source, enabled: false)
        XCTAssertFalse(fm.fileExists(atPath: disabled.appendingPathComponent(pack).path))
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
