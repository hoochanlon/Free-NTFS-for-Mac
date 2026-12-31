import Foundation
import XCTest
@testable import Nigate

final class LegacyNigateAliasTests: XCTestCase {
    private func fixture() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: directory) }
        return directory.appendingPathComponent(".zshrc")
    }

    private let old = "alias nigate='bash nigate.shortcut'"

    func testOnlyCommentsStandaloneLegacyLinesAndPreservesFileFormatting() throws {
        let file = try fixture()
        let quoted = "alias nigate=\"bash nigate.shortcut\""
        let before = "# 用户配置 🐈\r\n  \(old)\t\r\nalias ls='ls -G'\n\(quoted)"
        let after = "# 用户配置 🐈\r\n  # \(old)\t\r\nalias ls='ls -G'\n# \(quoted)"
        try Data(before.utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        let alias = LegacyNigateAlias(file: file)
        XCTAssertEqual(alias.status(), .detected)
        XCTAssertEqual(try Data(contentsOf: file), Data(before.utf8))
        XCTAssertTrue(try alias.disable())
        XCTAssertEqual(alias.status(), .absent)
        XCTAssertFalse(try alias.disable())
        XCTAssertEqual(try Data(contentsOf: file), Data(after.utf8))
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        XCTAssertEqual(attributes[.posixPermissions] as? NSNumber, NSNumber(value: 0o600))
    }

    func testNoConfigurationIsCreatedAndChangedCustomAliasesAreLeftAlone() throws {
        let file = try fixture()
        let alias = LegacyNigateAlias(file: file)
        XCTAssertEqual(alias.status(), .absent)
        XCTAssertFalse(try alias.disable())
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        try Data(old.utf8).write(to: file)
        XCTAssertEqual(alias.status(), .detected)
        let custom = ["# \(old)", "alias nigate='open -a Nigate'", "\(old); echo test",
                      "alias nigate='bash nigate.shortcut --verbose'", "alias other='bash nigate.shortcut'"]
            .joined(separator: "\n")
        try Data(custom.utf8).write(to: file)
        XCTAssertFalse(try alias.disable())
        XCTAssertEqual(try Data(contentsOf: file), Data(custom.utf8))
    }

    func testSymlinkIsNotFollowedAndTargetIsUnchanged() throws {
        let file = try fixture()
        let target = file.deletingLastPathComponent().appendingPathComponent("dotfiles")
        try Data(old.utf8).write(to: target)
        try FileManager.default.createSymbolicLink(at: file, withDestinationURL: target)
        let alias = LegacyNigateAlias(file: file)
        XCTAssertEqual(alias.status(), .manual)
        XCTAssertThrowsError(try alias.disable())
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: file.path), target.path)
        XCTAssertEqual(try Data(contentsOf: target), Data(old.utf8))
    }

    func testInvalidUTF8AndReadOnlyConfigurationAreNotRewritten() throws {
        let file = try fixture()
        let alias = LegacyNigateAlias(file: file)
        let bytes = Data([0xff, 0x0a]) + Data(old.utf8)
        try bytes.write(to: file)
        XCTAssertEqual(alias.status(), .manual)
        XCTAssertThrowsError(try alias.disable())
        XCTAssertEqual(try Data(contentsOf: file), bytes)
        try Data(old.utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: file.path)
        XCTAssertEqual(alias.status(), .manual)
        XCTAssertThrowsError(try alias.disable())
        XCTAssertEqual(try Data(contentsOf: file), Data(old.utf8))
    }
}
