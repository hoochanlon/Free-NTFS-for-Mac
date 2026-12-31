import Foundation
import XCTest
@testable import Nigate

@MainActor
final class CommandLineToolTests: XCTestCase {
    // Mirror the release layout without touching the real /usr/local or requesting authorization.
    private struct Fixture {
        let root: URL
        let app: URL
        let launcher: URL
        let link: URL
        let tool: CommandLineTool

        init() throws {
            root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            app = root.appendingPathComponent("Applications/Nigate Dev's.app")
            launcher = app.appendingPathComponent("Contents/Resources/bin/nigate")
            link = root.appendingPathComponent("usr/local/bin/nigate")
            tool = CommandLineTool(bundleURL: app, root: root)
            try FileManager.default.createDirectory(at: launcher.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: root.appendingPathComponent("usr"), withIntermediateDirectories: true)
            try Data("#!/bin/sh\nexit 0\n".utf8).write(to: launcher)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: launcher.path)
        }
    }

    private func fixture() throws -> Fixture {
        let fixture = try Fixture()
        let root = fixture.root
        addTeardownBlock { try FileManager.default.removeItem(at: root) }
        return fixture
    }

    private func firstLaunchDefaults() throws -> UserDefaults {
        let suite = "CommandLineToolTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return defaults
    }

    func testSourceAndUnavailableSettingsAreInformativeWithoutLinkActions() async {
        let source = CommandLineToolUI(isSwiftPM: true)
        XCTAssertEqual(source.statusLabel, L10n.t("settings.commandLineTool.sourceStatus"))
        XCTAssertEqual(source.detail, L10n.t("settings.commandLineTool.sourceDescription"))
        XCTAssertEqual(source.commandOrPath, "swift run nigate --help")
        XCTAssertFalse(source.canPerformAction)

        let unavailable = CommandLineToolUI(isSwiftPM: false)
        XCTAssertEqual(unavailable.statusLabel, L10n.t("settings.commandLineTool.unavailableStatus"))
        XCTAssertEqual(unavailable.detail, L10n.t("settings.commandLineTool.unavailable"))
        XCTAssertNil(unavailable.commandOrPath)
        XCTAssertFalse(unavailable.canPerformAction)
    }

    func testSourceBuildCannotReplaceOrRemoveInstalledLink() async throws {
        let f = try fixture()
        try await f.tool.install()
        let dev = CommandLineTool(bundleURL: f.root.appendingPathComponent(".build/debug"), root: f.root)
        let defaults = try firstLaunchDefaults()
        XCTAssertEqual(dev.status(), .unavailable)
        XCTAssertEqual(dev.installOnFirstLaunch(defaults: defaults), .skipped)
        XCTAssertThrowsError(try dev.installLink())
        XCTAssertThrowsError(try dev.uninstall())
        XCTAssertThrowsError(try dev.repairLink())
        XCTAssertEqual(f.tool.status(), .installed)
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .installed)
    }

    func testUninstallLeavesAppAndRespectsFirstLaunchOptOut() async throws {
        let f = try fixture()
        let defaults = try firstLaunchDefaults()
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .installed)
        try f.tool.uninstall()
        try f.tool.uninstall()
        XCTAssertEqual(f.tool.status(), .available)
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: f.launcher.path))
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .skipped)
        try await f.tool.install()
        XCTAssertEqual(f.tool.status(), .installed)
    }

    func testRepairOnlyRecognizesMissingStandardBundles() async throws {
        for name in ["Nigate.app", "Nigate-Lite.app"] {
            let f = try fixture()
            let fm = FileManager.default
            let old = f.app.deletingLastPathComponent().appendingPathComponent(name)
            let target = old.appendingPathComponent("Contents/Resources/bin/nigate")
            try fm.createDirectory(at: f.link.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.createSymbolicLink(at: f.link, withDestinationURL: target)
            XCTAssertEqual(f.tool.status(), .stale)
            XCTAssertThrowsError(try f.tool.uninstall())
            try fm.createDirectory(at: old, withIntermediateDirectories: true)
            try await verifyConflict(f.tool)
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.copyItem(at: f.launcher, to: target)
            try await verifyConflict(f.tool)
            try fm.removeItem(at: old)
            try f.tool.repairLink()
            XCTAssertEqual(f.tool.status(), .installed)
            XCTAssertEqual(try fm.destinationOfSymbolicLink(atPath: f.link.path), f.launcher.path)
        }
    }

    func testFirstLaunchInstallsOnceAndRespectsExternalRemoval() async throws {
        let f = try fixture()
        let defaults = try firstLaunchDefaults()
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .installed)
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: f.link.path), f.launcher.path)
        try FileManager.default.removeItem(at: f.link)
        let nextLaunch = CommandLineTool(bundleURL: f.app, root: f.root)
        XCTAssertEqual(nextLaunch.installOnFirstLaunch(defaults: defaults), .skipped)
        XCTAssertEqual(nextLaunch.status(), .available)
        try await nextLaunch.install()
        XCTAssertEqual(nextLaunch.status(), .installed)
    }

    func testExistingInstallationAlsoRespectsExternalRemoval() async throws {
        let f = try fixture()
        let defaults = try firstLaunchDefaults()
        try await f.tool.install()
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .installed)
        try FileManager.default.removeItem(at: f.link)
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .skipped)
        XCTAssertEqual(f.tool.status(), .available)
    }

    func testLaunchOutsideApplicationsDoesNotConsumeFirstLaunch() async throws {
        let f = try fixture()
        let defaults = try firstLaunchDefaults()
        let moved = f.root.appendingPathComponent("Nigate.app")
        try FileManager.default.moveItem(at: f.app, to: moved)
        let outside = CommandLineTool(bundleURL: moved, root: f.root)
        XCTAssertEqual(outside.installOnFirstLaunch(defaults: defaults), .skipped)
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.link.path))
        try FileManager.default.moveItem(at: moved, to: f.app)
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .installed)
    }

    func testFirstLaunchLeavesConflictingCommandIntact() async throws {
        let f = try fixture()
        let defaults = try firstLaunchDefaults()
        try FileManager.default.createDirectory(at: f.link.deletingLastPathComponent(), withIntermediateDirectories: true)
        let existing = Data("another command".utf8)
        try existing.write(to: f.link)
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .skipped)
        XCTAssertEqual(try Data(contentsOf: f.link), existing)
        try FileManager.default.removeItem(at: f.link)
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .skipped)
        XCTAssertEqual(f.tool.status(), .available)
    }

    func testReadOnlyBinRequestsConsentOnlyOnceWithoutInstalling() async throws {
        let f = try fixture()
        let defaults = try firstLaunchDefaults()
        let fm = FileManager.default
        let bin = f.link.deletingLastPathComponent()
        try fm.createDirectory(at: bin, withIntermediateDirectories: true)
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: bin.path)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.path) }
        try XCTSkipIf(fm.isWritableFile(atPath: bin.path), "Current user can bypass directory permissions")
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .needsAuthorization)
        XCTAssertEqual(f.tool.status(), .available)
        XCTAssertEqual(f.tool.installOnFirstLaunch(defaults: defaults), .skipped)
        XCTAssertFalse(fm.fileExists(atPath: f.link.path))

        let manual = CommandLineTool(bundleURL: f.app, root: f.root, allowAuthorization: false)
        XCTAssertThrowsError(try manual.installLink()) { XCTAssertTrue($0 is CommandLineTool.AuthorizationRequired) }
        XCTAssertEqual(manual.status(), .available)
    }

    func testLinkChangesRequestConsentOnlyForPermissionErrors() async throws {
        let f = try fixture()
        let fm = FileManager.default
        let bin = f.link.deletingLastPathComponent()
        let manual = CommandLineTool(bundleURL: f.app, root: f.root, allowAuthorization: false)
        try manual.installLink()
        XCTAssertEqual(manual.status(), .installed)
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: bin.path)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.path) }
        try XCTSkipIf(fm.isWritableFile(atPath: bin.path), "Current user can bypass directory permissions")
        XCTAssertThrowsError(try manual.uninstall()) { XCTAssertTrue($0 is CommandLineTool.AuthorizationRequired) }
        XCTAssertEqual(manual.status(), .installed)

        // 让测试链接指向已删除的标准版，再验证未确认前不会改动旧链接。
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.path)
        try manual.uninstall()
        let missing = f.root.appendingPathComponent("Applications/Nigate.app/Contents/Resources/bin/nigate")
        try fm.createSymbolicLink(at: f.link, withDestinationURL: missing)
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: bin.path)
        XCTAssertThrowsError(try manual.repairLink()) { XCTAssertTrue($0 is CommandLineTool.AuthorizationRequired) }
        XCTAssertEqual(try fm.destinationOfSymbolicLink(atPath: f.link.path), missing.path)
        XCTAssertThrowsError(try manual.installLink()) { XCTAssertFalse($0 is CommandLineTool.AuthorizationRequired) }
    }

    func testLinkConfirmationKeepsConsentBoundToTheActionAndRespectsCancel() async throws {
        let ui = CommandLineToolUI(isSwiftPM: false)
        let model = AppModel(settings: AppSettings()) { _ in }
        var accepted: [CommandLineToolUI.Action] = []
        for action in [CommandLineToolUI.Action.install, .installAndRepair, .repairLink, .uninstall] {
            let prompt = try XCTUnwrap(ui.linkConfirmation(for: action) { accepted.append(action) })
            XCTAssertEqual(prompt.authorization?.path, "/usr/local/bin/nigate")
            let note = action == .uninstall ? "uninstallAuthorization" : "authorizationNote"
            XCTAssertEqual(prompt.authorization?.note, L10n.t("settings.commandLineTool.\(note)"))
            XCTAssertEqual(prompt.critical, action == .uninstall)
            if action == .installAndRepair {
                XCTAssertTrue(prompt.message.contains(L10n.t("settings.commandLineTool.aliasDetected")))
            }
            model.windowConfirm = prompt
            model.cancelWindowConfirm()
            XCTAssertNil(model.windowConfirm)
            XCTAssertTrue(accepted.isEmpty)
            model.windowConfirm = prompt
            model.acceptWindowConfirm()
            model.acceptWindowConfirm()
            XCTAssertEqual(accepted, [action])
            accepted.removeAll()
        }
        XCTAssertNil(ui.linkConfirmation(for: .repairAlias) { XCTFail("Alias repair is not a privileged action") })
    }

    func testInstallIsIdempotentAndLeavesLauncherIntactAfterExternalRemoval() async throws {
        let f = try fixture()
        XCTAssertEqual(f.tool.status(), .available)
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.link.deletingLastPathComponent().path))
        try await f.tool.install()
        try await f.tool.install()
        XCTAssertEqual(f.tool.status(), .installed)
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: f.link.path), f.launcher.path)
        try FileManager.default.removeItem(at: f.link)
        XCTAssertEqual(f.tool.status(), .available)
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.link.path))
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: f.launcher.path))
    }

    func testForeignEntryIsNeverReplacedOrRemoved() async throws {
        let f = try fixture()
        let fm = FileManager.default
        try await f.tool.install()
        try fm.removeItem(at: f.link)
        let other = f.root.appendingPathComponent("another-command")
        try fm.createSymbolicLink(at: f.link, withDestinationURL: other)
        try await verifyConflict(f.tool)
        XCTAssertEqual(try fm.destinationOfSymbolicLink(atPath: f.link.path), other.path)
        try Data("other".utf8).write(to: other)
        try await verifyConflict(f.tool)
        XCTAssertEqual(try fm.destinationOfSymbolicLink(atPath: f.link.path), other.path)
        try fm.removeItem(at: f.link)
        let existing = Data("unrelated".utf8)
        try existing.write(to: f.link)
        try await verifyConflict(f.tool)
        XCTAssertEqual(try Data(contentsOf: f.link), existing)
        try fm.removeItem(at: f.link)
        try fm.createDirectory(at: f.link, withIntermediateDirectories: false)
        try await verifyConflict(f.tool)
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: f.link.path), [])
    }

    func testRedirectedBinDirectoryIsNotModified() async throws {
        let f = try fixture()
        let bin = f.link.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: bin.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: bin, withDestinationURL: f.root)
        try await verifyConflict(f.tool)
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.root.appendingPathComponent("nigate").path))
    }

    func testRequiresInstalledBundleWithExecutableLauncher() async throws {
        let f = try fixture()
        let moved = f.root.appendingPathComponent("Nigate.app")
        try FileManager.default.moveItem(at: f.app, to: moved)
        XCTAssertEqual(CommandLineTool(bundleURL: moved, root: f.root).status(), .unavailable)
        XCTAssertEqual(f.tool.status(), .unavailable)
        try FileManager.default.moveItem(at: moved, to: f.app)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: f.launcher.path)
        XCTAssertEqual(f.tool.status(), .unavailable)
        do {
            try await f.tool.install()
            XCTFail("Missing executable should prevent installation")
        } catch { }
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.link.path))
    }

    private func verifyConflict(_ tool: CommandLineTool) async throws {
        XCTAssertEqual(tool.status(), .conflict)
        XCTAssertThrowsError(try tool.uninstall())
        XCTAssertThrowsError(try tool.repairLink())
        do {
            try await tool.install()
            XCTFail("Installation must reject conflicts")
        } catch { }
        XCTAssertEqual(tool.status(), .conflict)
    }
}
