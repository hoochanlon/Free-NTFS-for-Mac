import NigateFSKitCore
import SwiftUI
import XCTest
@testable import Nigate

extension LanguageSettingsTests {
    @MainActor
    private func popup(in view: NSView) -> NSPopUpButton? {
        if let button = view as? NSPopUpButton { return button }
        for subview in view.subviews {
            if let button = popup(in: subview) { return button }
        }
        return nil
    }

    func testDeveloperIDNoteOnlyExplainsSharedBuildLimitations() {
        var plane = NigateFSKitControlPlaneState(systemSupported: true, extensionInstalled: false,
                                                extensionEnabled: false, diagnostic: .extensionNotRegistered)
        func showsNote(_ issue: MountAuthorization.InstallationIssue?, status: MountAuthorization.Status = .unavailable) -> Bool {
            ExperimentalOptionState.showsDeveloperIDNote(status: status, issue: issue, fsKit: plane)
        }

        XCTAssertTrue(showsNote(.sourceBuild))
        XCTAssertTrue(showsNote(.signing))
        XCTAssertFalse(showsNote(nil))
        XCTAssertFalse(showsNote(.location))
        XCTAssertFalse(showsNote(.components))
        XCTAssertFalse(showsNote(.signing, status: .enabled))
        plane.diagnostic = .extensionNotBundled
        XCTAssertTrue(showsNote(.signing))
        plane.diagnostic = .moduleEntitlementMissing
        XCTAssertTrue(showsNote(.sourceBuild))
        plane.diagnostic = .extensionDisabled
        XCTAssertFalse(showsNote(.sourceBuild))
        plane.diagnostic = .moduleSignatureUnverified
        XCTAssertFalse(showsNote(.sourceBuild))
        plane.extensionInstalled = true
        plane.extensionEnabled = true
        plane.hasModuleEntitlement = true
        plane.diagnostic = nil
        XCTAssertFalse(showsNote(.sourceBuild))
        plane = .unavailable
        XCTAssertFalse(showsNote(.sourceBuild))
    }

    func testSharedSigningNoteKeepsUnavailableOptionsDisabled() {
        let mount = ExperimentalOptionState.mountBackend(available: false, diagnostic: .extensionNotRegistered,
                                                         authorization: .password, showSigningNote: true)
        XCTAssertFalse(mount.canSelect)
        XCTAssertEqual(mount.note, L10n.t("settings.mountBackendSummary"))
        let authorization = ExperimentalOptionState.authorization(mode: .password, backend: .ntfs3gCompatibility,
                                                                  status: .unavailable, issue: .sourceBuild,
                                                                  showSigningNote: true)
        XCTAssertFalse(authorization.canSelect)
        XCTAssertEqual(authorization.note, L10n.t("settings.authorization.passwordNote"))
    }

    func testExperimentalSettingsExplainConflictsAndKeepSetupAvailable() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        L10n.apply(.zhCN)
        let ready = ExperimentalOptionState.mountBackend(available: true, diagnostic: nil, authorization: .password)
        XCTAssertTrue(ready.canSelect)
        XCTAssertEqual(ready.note, L10n.t("settings.mountBackendDesc"))
        let blocked = ExperimentalOptionState.mountBackend(available: true, diagnostic: nil, authorization: .system)
        XCTAssertFalse(blocked.canSelect)
        XCTAssertEqual(blocked.note, L10n.t("settings.fsKitRequiresPassword"))
        let missing = ExperimentalOptionState.mountBackend(available: false, diagnostic: .extensionNotRegistered,
                                                          authorization: .system)
        XCTAssertFalse(missing.canSelect)
        XCTAssertEqual(missing.note, L10n.t("settings.fsKitNotRegistered"))
        let incompatible = ExperimentalOptionState.authorization(mode: .password, backend: .fsKit,
                                                                 status: .enabled, issue: nil)
        XCTAssertFalse(incompatible.canSelect)
        XCTAssertTrue(incompatible.note.contains("ntfs-3g"))
        for status in [MountAuthorization.Status.missing, .pending, .enabled] {
            let state = ExperimentalOptionState.authorization(mode: .password, backend: .ntfs3gCompatibility,
                                                              status: status, issue: nil)
            XCTAssertTrue(state.canSelect)
            XCTAssertEqual(state.note, L10n.t("settings.authorization.passwordNote"))
        }
        let saved = ExperimentalOptionState.authorization(mode: .system, backend: .ntfs3gCompatibility,
                                                          status: .unavailable, issue: .sourceBuild)
        XCTAssertFalse(saved.canSelect)
        XCTAssertEqual(saved.note, L10n.t("settings.authorization.sourceBuild"))
    }

    @MainActor
    func testAuthorizationPickerWaitsForConfirmedSelection() throws {
        _ = NSApplication.shared
        var requested: MountAuthorizationMode?
        func picker(_ mode: MountAuthorizationMode, available: Bool) -> some View {
            AuthorizationModePicker(selection: mode, canSelectSystem: available) { requested = $0 }
                .fixedSize()
        }
        let host = NSHostingView(rootView: picker(.password, available: false))
        host.frame = NSRect(x: 0, y: 0, width: 300, height: 60)
        host.layoutSubtreeIfNeeded()
        let button = try XCTUnwrap(popup(in: host))
        let menu = try XCTUnwrap(button.menu)
        menu.update()
        let items = menu.items.filter { !$0.isHidden }
        let password = L10n.t("settings.authorization.password")
        let system = L10n.t("settings.authorization.system")
        XCTAssertTrue(menu.showsStateColumn)
        XCTAssertEqual(items.map(\.title), [password, L10n.t("settings.unavailableOption", ["name": system])])
        XCTAssertTrue(try XCTUnwrap(items.first).isEnabled)
        XCTAssertTrue(items.allSatisfy { $0.image == nil })
        XCTAssertEqual(items.map(\.state), [.on, .off])
        let unavailable = try XCTUnwrap(items.last)
        XCTAssertNotNil(unavailable.offStateImage)
        XCTAssertFalse(unavailable.isEnabled)
        button.select(unavailable)
        button.sendAction(button.action, to: button.target)
        XCTAssertNil(requested)

        host.rootView = picker(.password, available: true)
        host.layoutSubtreeIfNeeded()
        let ready = try XCTUnwrap(popup(in: host))
        ready.select(try XCTUnwrap(ready.lastItem))
        ready.sendAction(ready.action, to: ready.target)
        XCTAssertEqual(requested, .system)
        XCTAssertEqual(ready.title, password)
        XCTAssertEqual(ready.selectedItem?.title, password)
        XCTAssertNil(ready.image)

        host.rootView = picker(.system, available: true)
        host.layoutSubtreeIfNeeded()
        let confirmed = try XCTUnwrap(popup(in: host))
        XCTAssertEqual(confirmed.itemArray.filter { !$0.isHidden }.map(\.state), [.off, .on])
        XCTAssertEqual(confirmed.title, system)
        XCTAssertNotNil(confirmed.image)
        confirmed.selectItem(at: 1)
        confirmed.sendAction(confirmed.action, to: confirmed.target)
        XCTAssertEqual(requested, .password)
    }

    @MainActor
    func testMountBackendPickerUsesOneStateColumn() throws {
        _ = NSApplication.shared
        var selectedFSKit = false
        let picker = MountBackendPicker(selection: .ntfs3gCompatibility, canSelectFSKit: false) {
            selectedFSKit = $0 == .fsKit
        }
        let host = NSHostingView(rootView: picker.fixedSize())
        host.frame = NSRect(x: 0, y: 0, width: 300, height: 60)
        host.layoutSubtreeIfNeeded()
        let button = try XCTUnwrap(popup(in: host))
        let menu = try XCTUnwrap(button.menu)
        menu.update()
        let items = menu.items.filter { !$0.isHidden }
        XCTAssertEqual(items.count, 2)
        XCTAssertTrue(menu.showsStateColumn)
        XCTAssertTrue(items.allSatisfy { $0.image == nil })
        XCTAssertEqual(items.map(\.state), [.on, .off])
        let fsKit = try XCTUnwrap(items.last)
        XCTAssertNotNil(fsKit.offStateImage)
        XCTAssertFalse(fsKit.isEnabled)
        XCTAssertEqual(fsKit.title, L10n.t("settings.unavailableOption", ["name": "FSKit"]))
        XCTAssertTrue(try XCTUnwrap(items.first).isEnabled)
        button.select(fsKit)
        button.sendAction(button.action, to: button.target)
        XCTAssertFalse(selectedFSKit)

        host.rootView = MountBackendPicker(selection: .fsKit, canSelectFSKit: true, select: picker.select).fixedSize()
        host.layoutSubtreeIfNeeded()
        let updated = try XCTUnwrap(popup(in: host))
        XCTAssertEqual(updated.itemArray.filter { !$0.isHidden }.map(\.state), [.off, .on])
        XCTAssertEqual(updated.title, L10n.t("settings.fsKitBackend"))
        XCTAssertNotNil(updated.image)
        updated.sendAction(updated.action, to: updated.target)
        XCTAssertTrue(selectedFSKit)
    }

    @MainActor
    func testRenderedPicker() async throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        L10n.apply(.zhCN)
        _ = NSApplication.shared
        var current = AppLanguage.zhCN
        let picker = LanguagePicker(selection: Binding(get: { current }, set: { current = $0 }))
        let host = NSHostingView(rootView: picker.fixedSize())
        host.frame = NSRect(x: 0, y: 0, width: 300, height: 60)
        host.layoutSubtreeIfNeeded()
        let popup = try XCTUnwrap(self.popup(in: host))
        let options = popup.itemArray.filter { !$0.isHidden }
        XCTAssertEqual(options.map(\.title), [
            "跟随系统", "简体中文", "正體中文", "日本語", "한국어", "English", "Deutsch",
            "Русский", "Українська", "Español", "Português", "Français"
        ])
        XCTAssertEqual(popup.title, "简体中文")
        XCTAssertNotNil(popup.image)
        XCTAssertTrue(popup.itemArray.allSatisfy { $0.image != nil })
        XCTAssertEqual(options.filter { $0.state == .on }.map(\.title), ["简体中文"])

        // 模拟语言行位于窗口底部；移动窗口后应重新计算菜单边界。
        let window = NSWindow(contentRect: NSRect(x: 80, y: 100, width: 480, height: 440),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView?.addSubview(host)
        XCTAssertTrue(popup.pullsDown)
        let menu = try XCTUnwrap(popup.menu)
        for y in [100.0, 160.0] {
            window.setFrameOrigin(NSPoint(x: 80, y: y))
            let bounds = try XCTUnwrap(menu.delegate?.confinementRect?(for: menu, on: nil))
            XCTAssertTrue(window.convertToScreen(window.contentLayoutRect).contains(bounds))
            let anchor = window.convertToScreen(popup.convert(popup.bounds, to: nil))
            XCTAssertLessThan(anchor.minY - bounds.minY, menu.size.height)
            XCTAssertGreaterThan(bounds.maxY - anchor.maxY, menu.size.height)
        }
        for (title, language) in [("한국어", AppLanguage.ko), ("Українська", .uk), ("Español", .esMX), ("Português", .ptBR), ("Français", .fr)] {
            popup.selectItem(withTitle: title)
            popup.sendAction(popup.action, to: popup.target)
            XCTAssertEqual(current, language)
        }
    }
}
