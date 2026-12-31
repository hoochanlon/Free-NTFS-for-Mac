import Darwin
import Foundation
import XCTest
@testable import Nigate

@MainActor
final class ApplicationUninstallerTests: XCTestCase {
    /// Real files only under a unique test root; no system services, Trash or package manager.
    private final class Fixture {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        var app: URL { root.appendingPathComponent("Applications/Nigate.app") }
        var lite: URL { root.appendingPathComponent("Applications/Nigate-Lite.app") }
        var library: URL { root.appendingPathComponent("Library") }
        var profile: URL { library.appendingPathComponent("Application Support/Nigate") }
        var settings: URL { profile.appendingPathComponent("settings.json") }
        var cache: URL { library.appendingPathComponent("Caches/\(appId)") }
        var link: URL { root.appendingPathComponent("usr/local/bin/nigate") }
        var tool: CommandLineTool { CommandLineTool(bundleURL: app, root: root) }
        var answers = ["y", ""]
        var prompts: [String] = []
        var events: [String] = []
        var drivers = ["apfs"]
        var onPrompt: (() throws -> Void)?
        var failTrash = false
        var failPackage = false

        func create() throws {
            let fm = FileManager.default
            let launcher = app.appendingPathComponent("Contents/Resources/bin/nigate")
            for url in [launcher.deletingLastPathComponent(), cache, profile.appendingPathComponent("Backgrounds"),
                        link.deletingLastPathComponent()] {
                try fm.createDirectory(at: url, withIntermediateDirectories: true)
            }
            try Data().write(to: launcher)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: launcher.path)
            try fm.createSymbolicLink(at: link, withDestinationURL: launcher)
            try Data("{}".utf8).write(to: settings)
        }

        @MainActor
        func run() throws -> Bool {
            let uninstaller = ApplicationUninstaller(
                app: app, root: root, library: library, otherCopies: { false },
                unregister: {
                    self.events.append("unregister")
                    return { self.events.append("restore") }
                },
                clearPreferences: { self.events.append("preferences") },
                trash: { url in
                    XCTAssertEqual(url.path, self.app.path)
                    if self.failTrash { throw POSIXError(.EACCES) }
                    try FileManager.default.moveItem(at: url, to: self.root.appendingPathComponent("Trash.app"))
                    self.events.append("app")
                }
            )
            return try uninstaller.run(using: Uninstaller(
                language: .en, exists: { $0 == "/opt/homebrew/bin/brew" }, drivers: { self.drivers },
                answer: { prompt in
                    self.prompts.append(prompt)
                    do { try self.onPrompt?() } catch { XCTFail("\(error)") }
                    return self.answers.isEmpty ? nil : self.answers.removeFirst()
                }, loadHomebrewScript: { XCTFail("Unexpected download"); return "" },
                command: { path, args, _ in
                    XCTAssertEqual(path, "/opt/homebrew/bin/brew")
                    switch args {
                    case ["--prefix"]: return "/opt/homebrew"
                    case ["list", "--formula", "-1"]: return "fswatch\n"
                    case ["list", "--cask", "-1"]: return ""
                    case ["uninstall", "--formula", "fswatch"]:
                        if self.failPackage { throw POSIXError(.EBUSY) }
                        self.events.append("fswatch")
                        return ""
                    default: XCTFail("Unexpected command: \(args)"); return ""
                    }
                }
            ))
        }
    }

    private func fixture() throws -> Fixture {
        let f = Fixture()
        try f.create()
        addTeardownBlock { [root = f.root] in try FileManager.default.removeItem(at: root) }
        return f
    }

    func testReturnOrEOFLeavesEverythingIntact() async throws {
        for answers in [[], [""], ["n"], ["maybe"]] {
            let f = try fixture()
            f.answers = answers
            XCTAssertFalse(try f.run())
            XCTAssertTrue(f.events.isEmpty)
            XCTAssertEqual(f.tool.status(), .installed)
            XCTAssertTrue(FileManager.default.fileExists(atPath: f.settings.path))
        }
    }

    func testLastCopyCleansOnlyKnownDataAndAsksSeparately() async throws {
        for remove in [false, true] {
            let f = try fixture()
            let unrelated = f.profile.appendingPathComponent("notes.txt")
            try Data().write(to: unrelated)
            f.answers = ["y", remove ? "yes" : ""]
            XCTAssertTrue(try f.run())
            XCTAssertEqual(f.events, (remove ? ["fswatch"] : []) + ["unregister", "app", "preferences"])
            XCTAssertEqual(f.prompts.count, 2)
            XCTAssertThrowsError(try FileManager.default.destinationOfSymbolicLink(atPath: f.link.path))
            for url in [f.app, f.settings, f.cache, f.profile.appendingPathComponent("Backgrounds"),
                        f.profile.appendingPathComponent("instance.lock")] {
                XCTAssertFalse(FileManager.default.fileExists(atPath: url.path), url.path)
            }
            XCTAssertTrue(FileManager.default.fileExists(atPath: unrelated.path))
        }
    }

    func testAnotherEditionKeepsSharedDataDependenciesAndItsOwnLink() async throws {
        let f = try fixture()
        let fm = FileManager.default
        try fm.copyItem(at: f.app, to: f.lite)
        try fm.removeItem(at: f.link)
        let lite = CommandLineTool(bundleURL: f.lite, root: f.root)
        try await lite.install()
        f.answers = ["y", "y"]
        XCTAssertTrue(try f.run())
        XCTAssertEqual(f.events, ["app"])
        XCTAssertEqual(f.prompts.count, 1)
        XCTAssertEqual(lite.status(), .installed)
        XCTAssertTrue(fm.fileExists(atPath: f.settings.path))
        XCTAssertTrue(fm.fileExists(atPath: f.cache.path))
    }

    func testSharedInstallOnlyRemovesOutgoingEditionsLink() async throws {
        let f = try fixture()
        let fm = FileManager.default
        try fm.copyItem(at: f.app, to: f.lite)
        XCTAssertTrue(try f.run())
        XCTAssertEqual(f.events, ["app"])
        XCTAssertThrowsError(try fm.destinationOfSymbolicLink(atPath: f.link.path))
        XCTAssertTrue(fm.fileExists(atPath: f.lite.path))
        XCTAssertTrue(fm.fileExists(atPath: f.settings.path))
    }

    func testFailedTrashRestoresLinkAndLoginItemWithoutClearingSettings() async throws {
        let f = try fixture()
        f.failTrash = true
        XCTAssertThrowsError(try f.run())
        XCTAssertEqual(f.events, ["unregister", "restore"])
        XCTAssertEqual(f.tool.status(), .installed)
        XCTAssertTrue(FileManager.default.fileExists(atPath: f.settings.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: f.cache.path))
    }

    func testDependencyFailureLeavesApplicationAndLinkInPlace() async throws {
        let f = try fixture()
        f.answers = ["y", "y"]
        f.failPackage = true
        XCTAssertThrowsError(try f.run())
        XCTAssertTrue(f.events.isEmpty)
        XCTAssertEqual(f.tool.status(), .installed)
        XCTAssertTrue(FileManager.default.fileExists(atPath: f.settings.path))
    }

    func testBusyVolumesAndRunningInstancePreventRemoval() async throws {
        let f = try fixture()
        for driver in ["macfuse", "NigateNTFS"] {
            f.drivers = [driver]
            XCTAssertThrowsError(try f.run())
            XCTAssertTrue(f.prompts.isEmpty)
        }
        f.drivers = ["apfs"]
        let lock = try XCTUnwrap(InstanceLock.openLock(at: f.profile.appendingPathComponent("instance.lock")))
        defer { close(lock) }
        XCTAssertThrowsError(try f.run())
        XCTAssertTrue(f.events.isEmpty)
        XCTAssertEqual(f.tool.status(), .installed)
    }

    func testRechecksOtherEditionAndMountsAfterPrompts() async throws {
        for newCopy in [true, false] {
            let f = try fixture()
            f.answers = ["y", "y"]
            f.onPrompt = { [unowned f] in
                guard f.prompts.count == 2 else { return }
                if newCopy { try FileManager.default.copyItem(at: f.app, to: f.lite) }
                else { f.drivers = ["macfuse"] }
            }
            XCTAssertThrowsError(try f.run())
            XCTAssertTrue(f.events.isEmpty)
            XCTAssertEqual(f.tool.status(), .installed)
        }
    }

    func testRedirectedProfileAndUnrelatedCommandAreProtected() async throws {
        let f = try fixture()
        let fm = FileManager.default
        let actual = f.root.appendingPathComponent("Unrelated")
        try fm.moveItem(at: f.profile, to: actual)
        try fm.createSymbolicLink(at: f.profile, withDestinationURL: actual)
        XCTAssertThrowsError(try f.run())
        XCTAssertTrue(f.events.isEmpty)
        XCTAssertTrue(fm.fileExists(atPath: f.settings.path))
        try fm.removeItem(at: f.profile)
        try fm.moveItem(at: actual, to: f.profile)
        try fm.removeItem(at: f.link)
        let payload = Data("not a Nigate link".utf8)
        try payload.write(to: f.link)
        XCTAssertTrue(try f.run())
        XCTAssertEqual(try Data(contentsOf: f.link), payload)
    }
}
