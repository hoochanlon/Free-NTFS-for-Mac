import NigateFSKitCore
import SwiftUI
import XCTest
@testable import Nigate

final class LanguageSettingsTests: XCTestCase {
    @MainActor
    func testLiteAndFullDisplayNames() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let settings = AppSettings()
        let lite = AppModel(settings: settings, hasGuide: false) { _ in }
        let full = AppModel(settings: settings, hasGuide: true) { _ in }
        XCTAssertEqual(lite.appDisplayName, "Nigate Lite")
        XCTAssertEqual(full.appDisplayName, "Nigate")
    }

    @MainActor
    func testLiteFallsBackWithoutOverwritingFullGuidePreference() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        var saved = AppSettings()
        saved.startupTab = .help
        let lite = AppModel(settings: saved, hasGuide: false) { saved = $0 }
        XCTAssertEqual(lite.tab, .dependencies)
        XCTAssertEqual(lite.startupTab, .dependencies)
        lite.setTab(.devices)
        lite.setTab(.help)
        XCTAssertEqual(lite.tab, .devices)

        lite.settings.confirmEject = false
        lite.persist()
        XCTAssertFalse(saved.confirmEject)
        XCTAssertEqual(saved.startupTab, .help)
        let full = AppModel(settings: saved) { _ in }
        XCTAssertTrue(full.hasGuide)
        XCTAssertEqual(full.startupTab, .help)
        XCTAssertEqual(full.tab, .help)
    }

    @MainActor
    func testLiteAndFullShareCustomSkinPreferences() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let skinID = UUID().uuidString
        let order = [skinID, "\(UUID().uuidString).mp4"]
        var saved = AppSettings()
        saved.skinID = skinID
        saved.customSkinOrder = order

        let lite = AppModel(settings: saved, hasGuide: false) { saved = $0 }
        XCTAssertEqual(lite.activeSkinID, skinID)
        XCTAssertFalse(lite.hasSkins)
        lite.setTab(.skins)
        XCTAssertEqual(lite.tab, .dependencies)

        lite.settings.skinID = order[1]
        lite.persist()
        XCTAssertEqual(saved.skinID, order[1])
        XCTAssertEqual(saved.customSkinOrder, order)

        let full = AppModel(settings: saved, hasGuide: true) { _ in }
        XCTAssertEqual(full.activeSkinID, order[1])
        full.setTab(.skins)
        XCTAssertEqual(full.tab, .skins)
    }

    @MainActor
    func testLitePersistsAvailableStartupTabsOnly() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        var saved = AppSettings()
        let lite = AppModel(settings: saved, hasGuide: false) { saved = $0 }
        for tab in [AppTab.devices, .settings, .dependencies] {
            lite.startupTab = tab
            lite.startupTab = .help
            XCTAssertEqual(lite.startupTab, tab)
            XCTAssertEqual(saved.startupTab, tab)
        }
    }
    func testVolumeActivityLabelsCountVolumesBeforeDescribingActivity() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let active = "status.activeVolumeCount"
        let deleting = "status.deletingVolumeCount"

        L10n.apply(.zhCN)
        for count in [0, 1, 2] {
            XCTAssertEqual(L10n.volumeActivity(active, count: count), "\(count) 个卷活动中")
            XCTAssertEqual(L10n.volumeActivity(deleting, count: count), "\(count) 个卷数据删除中")
        }

        L10n.apply(.en)
        for (count, volumes) in [(0, "0 volumes"), (1, "1 volume"), (2, "2 volumes")] {
            XCTAssertEqual(L10n.volumeActivity(active, count: count), "\(volumes) active")
            XCTAssertEqual(L10n.volumeActivity(deleting, count: count), "\(volumes): deleting data")
        }
    }

    func testVolumeActivityUsesRussianAndUkrainianCountForms() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let cases: [(AppLanguage, String, String)] = [(.ru, "тома", "томов"), (.uk, "томи", "томів")]
        for (language, few, many) in cases {
            L10n.apply(language)
            for (count, noun) in [(0, many), (1, "том"), (2, few), (5, many), (11, many),
                                  (12, many), (14, many), (21, "том"), (22, few), (111, many)] {
                for key in ["status.activeVolumeCount", "status.deletingVolumeCount"] {
                    let text = L10n.volumeActivity(key, count: count)
                    XCTAssertTrue(text.hasPrefix("\(count) \(noun):"), "\(language): \(text)")
                }
            }
        }
    }
    func testConfirmBatchActionsDefaultsOnForLegacySettingsAndPersistsFalse() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(#"{"themeIsLight":false}"#.utf8).write(to: url)

        var settings = SettingsStore.load(from: url)
        XCTAssertFalse(settings.themeIsLight)
        XCTAssertTrue(settings.confirmBatchActions)

        settings.confirmBatchActions = false
        SettingsStore.save(settings, to: url)
        XCTAssertFalse(SettingsStore.load(from: url).confirmBatchActions)
    }

    func testConfirmEjectDefaultsOnForNewAndLegacySettings() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertTrue(SettingsStore.load(from: url).confirmEject)

        try Data(#"{"confirmBatchActions":false}"#.utf8).write(to: url)
        let settings = SettingsStore.load(from: url)
        XCTAssertFalse(settings.confirmBatchActions)
        XCTAssertTrue(settings.confirmEject)
    }

    func testConfirmEjectPersistsIndependentlyOfBatchConfirmation() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        for (eject, batch) in [(false, true), (true, false), (false, false), (true, true)] {
            var settings = AppSettings()
            settings.confirmEject = eject
            settings.confirmBatchActions = batch
            SettingsStore.save(settings, to: url)

            let reloaded = SettingsStore.load(from: url)
            XCTAssertEqual(reloaded.confirmEject, eject)
            XCTAssertEqual(reloaded.confirmBatchActions, batch)
        }
    }

    func testAuthorizationSettingsInEveryLanguage() throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let expectedKeys: Set<String> = [
            "title", "password", "system", "passwordNote", "systemNote", "keep", "keepNote",
            "current", "active", "inactive", "revoke", "helper", "helperNote", "unavailable",
            "unavailableNote", "missing", "pending", "enabled", "install", "remove", "open",
            "enableTitle", "enableNote", "removeNote", "failed", "unsupported", "operationFailed", "switchFirst",
            "requiresNTFS3G", "sourceBuild", "freshProfile", "signing", "location", "components", "unverified"
        ]
        for language in AppLanguage.allCases where language != .system {
            let code = language.rawValue
            let url = try XCTUnwrap(L10n.resource("Locales/\(code).json"), code)
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any], code)
            let settings = try XCTUnwrap(json["settings"] as? [String: Any], code)
            let authorization = try XCTUnwrap(settings["authorization"] as? [String: String], code)
            XCTAssertEqual(Set(authorization.keys), expectedKeys, "\(code): settings.authorization")
            L10n.apply(language)
            let section = try XCTUnwrap(settings["experimental"] as? String, code)
            XCTAssertFalse(section.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, code)
            let signingNote = try XCTUnwrap(settings["developerIDNote"] as? String, code)
            for term in ["Nigate", "Apple Developer Program", "Developer ID", "FSKit"] {
                XCTAssertTrue(signingNote.contains(term), "\(code): \(term)")
            }
            let note = try AttributedString(markdown: signingNote)
            XCTAssertTrue(note.runs.contains { run in
                run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true &&
                    String(note[run.range].characters).contains("NTFS")
            }, code)
            let summary = try XCTUnwrap(settings["mountBackendSummary"] as? String, code)
            XCTAssertTrue(summary.contains("ntfs-3g") && summary.contains("macFUSE"), code)
            XCTAssertEqual(settings["fsKitBackend"] as? String, "FSKit", code)
            let unavailable = try XCTUnwrap(authorization["unavailable"], code)
            for key in ["settings.fsKitBackend", "settings.authorization.system"] {
                let name = L10n.t(key)
                let disabled = L10n.t("settings.unavailableOption", ["name": name])
                XCTAssertFalse(disabled.localizedCaseInsensitiveContains(section), "\(code): \(key)")
                XCTAssertTrue(disabled.contains(name), code)
                XCTAssertTrue(disabled.localizedCaseInsensitiveContains(unavailable), code)
                XCTAssertFalse(disabled.contains("{"), code)
            }
            for issue in MountAuthorization.InstallationIssue.allCases {
                let state = ExperimentalOptionState.authorization(mode: .password, backend: .ntfs3gCompatibility,
                                                                  status: .unavailable, issue: issue)
                XCTAssertFalse(state.canSelect, code)
                XCTAssertTrue(state.note.contains(try XCTUnwrap(authorization["passwordNote"])), code)
                XCTAssertTrue(state.note.contains(try XCTUnwrap(authorization[issue.rawValue])), code)
                XCTAssertFalse(state.note.contains("{"), code)
            }
            for key in ["fsKitNotRegistered", "fsKitDisabled", "fsKitUnverified", "fsKitRequiresPassword"] {
                XCTAssertTrue(try XCTUnwrap(settings[key] as? String).contains("FSKit"), "\(code): \(key)")
            }
            XCTAssertTrue(L10n.systemAuthorizationUnavailable.contains(section), code)
            for (key, value) in authorization {
                let path = "\(code): settings.authorization.\(key)"
                let text = key == "failed" ? L10n.systemAuthorizationUnavailable : value
                XCTAssertFalse(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, path)
                XCTAssertFalse(text.contains("{") || text.contains("}"), path)
            }
            let description = try XCTUnwrap(settings["passwordSessionDesc"] as? String, code)
            XCTAssertTrue(description.contains("Nigate"), "\(code): settings.passwordSessionDesc")
            let permanent = try XCTUnwrap(settings["passwordPermanentDesc"] as? String, code)
            XCTAssertTrue(permanent.contains("macOS"), "\(code): settings.passwordPermanentDesc")
            for key in ["savePassword", "onlyThisTime"] {
                let text = L10n.t("messages.passwordDialog.\(key)")
                XCTAssertFalse(text.isEmpty || text == "messages.passwordDialog.\(key)", code)
            }
        }
    }

    func testCommandLineToolHintAndGuidePathInEveryLanguage() throws {
        for language in AppLanguage.allCases where language != .system {
            let code = language.rawValue
            let url = try XCTUnwrap(L10n.resource("Locales/\(code).json"))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            let settings = try XCTUnwrap(json["settings"] as? [String: Any])
            let operations = try XCTUnwrap(settings["operationsAndSafety"] as? String, code)
            let tool = try XCTUnwrap(settings["commandLineTool"] as? [String: String], code)
            let title = try XCTUnwrap(tool["title"], code)
            let description = try XCTUnwrap(tool["description"], code)
            XCTAssertTrue(description.contains("{command}") && description.contains("{help}"), code)
            for key in ["staleStatus", "conflictStatus", "sourceStatus", "sourceDescription", "unavailableStatus", "unavailable",
                        "installTitle", "installAuthorization", "continueInstall", "repairAuthorization",
                        "authorizationNote", "uninstallAuthorization"] {
                XCTAssertFalse(try XCTUnwrap(tool[key], code).isEmpty, "\(code): \(key)")
            }
            for key in ["authorizationNote", "uninstallAuthorization"] {
                let note = try XCTUnwrap(tool[key], code)
                XCTAssertTrue(note.contains("macOS") && note.contains("Nigate"), "\(code): \(key)")
            }

            let guideURL = try XCTUnwrap(L10n.resource("Help/help.\(code).md"))
            let guide = try String(contentsOf: guideURL, encoding: .utf8)
            XCTAssertTrue(guide.contains("`\(SwiftPMCommand.helpCommand)`"), code)
            XCTAssertTrue(guide.split(whereSeparator: \.isNewline).contains { line in
                line.contains(operations) && line.contains(title)
            }, code)
        }
    }

    func testConfirmEjectUsesLocalizedButtonNameInEveryLanguage() throws {
        for language in AppLanguage.allCases where language != .system {
            let url = try XCTUnwrap(L10n.resource("Locales/\(language.rawValue).json"))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            let settings = try XCTUnwrap(json["settings"] as? [String: Any])
            let devices = try XCTUnwrap(json["devices"] as? [String: Any])
            let title = try XCTUnwrap(settings["confirmEject"] as? String, language.rawValue)
            let description = try XCTUnwrap(settings["confirmEjectDesc"] as? String, language.rawValue)
            let button = try XCTUnwrap(devices["eject"] as? String, language.rawValue)
            XCTAssertFalse(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, language.rawValue)
            XCTAssertTrue(description.contains(button), language.rawValue)
        }
    }

    func testProtectInteractionDefaultsAndPersistence() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertEqual(SettingsStore.load(from: url).protectInteractionMode, .swipe)
        for json in [#"{"restoreStatusLock":true}"#, #"{"restoreStatusLock":true,"protectInteractionMode":"unknown"}"#] {
            try Data(json.utf8).write(to: url)
            let settings = SettingsStore.load(from: url)
            XCTAssertEqual(settings.protectInteractionMode, .swipe)
            XCTAssertTrue(settings.restoreStatusLock)
        }
        for mode in ProtectInteractionMode.allCases {
            var settings = AppSettings()
            settings.protectInteractionMode = mode
            SettingsStore.save(settings, to: url)
            let saved = SettingsStore.load(from: url)
            XCTAssertEqual(saved.protectInteractionMode, mode)
            XCTAssertFalse(saved.restoreStatusLock)
        }
    }

    func testProtectSlideRequiresDeliberateMovementInTheCorrectDirection() {
        for locked in [false, true] {
            let direction: CGFloat = locked ? -1 : 1
            func slide(_ dx: CGFloat, _ dy: CGFloat = 0) -> ProtectSlide {
                ProtectSlide(locked: locked, translation: CGSize(width: dx * direction, height: dy))
            }
            let start: CGFloat = locked ? ProtectSlide.travel : 0
            XCTAssertFalse(slide(0).isComplete)
            XCTAssertFalse(slide(-50).isComplete)
            XCTAssertEqual(slide(-50).position, start)
            XCTAssertFalse(slide(ProtectSlide.travel / 2).isComplete)
            XCTAssertEqual(slide(ProtectSlide.travel / 2).position, ProtectSlide.travel / 2)
            XCTAssertFalse(slide(ProtectSlide.travel, 40).isComplete)
            XCTAssertTrue(slide(ProtectSlide.travel, -4).isComplete)
            XCTAssertTrue(slide(60).isComplete)
            XCTAssertEqual(slide(60).position, ProtectSlide.travel - start)
        }
    }

    @MainActor
    func testStatusLockRestoresOnlyWhenRequestedAndClearsOnUnlock() throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(#"{"preventSleep":false,"keepAwake":true}"#.utf8).write(to: url)
        func launch() -> AppModel {
            AppModel(settings: SettingsStore.load(from: url)) { SettingsStore.save($0, to: url) }
        }

        let first = launch()
        XCTAssertFalse(AppSettings().restoreStatusLock)
        XCTAssertFalse(first.protectLocked)
        first.restoreStatusLock = true
        XCTAssertFalse(first.restoreStatusLock)
        first.toggleProtect()
        first.persist()
        XCTAssertFalse(launch().protectLocked)

        first.restoreStatusLock = true
        let restored = launch()
        XCTAssertTrue(restored.protectLocked)
        XCTAssertTrue(restored.restoreStatusLock)
        restored.cycleSleep()
        restored.sleepMode = .off
        XCTAssertEqual(restored.sleepMode, .always)

        restored.restoreStatusLock = false
        XCTAssertTrue(restored.protectLocked)
        XCTAssertFalse(launch().protectLocked)
        restored.restoreStatusLock = true
        restored.toggleProtect()
        XCTAssertFalse(restored.protectLocked)
        XCTAssertFalse(restored.restoreStatusLock)
        XCTAssertFalse(launch().protectLocked)
    }

    @MainActor
    func testSleepModeSelectionAndCyclingRespectStatusLock() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        var saved: [SleepMode] = []
        let model = AppModel(settings: AppSettings()) { saved.append($0.sleepMode) }
        // 仅验证偏好设置，避免测试在系统上创建防休眠断言。
        model.sleepGuard.stop()
        XCTAssertEqual(model.sleepMode, .smart)

        model.sleepMode = .always
        model.sleepMode = .always
        XCTAssertTrue(model.settings.keepAwake)
        XCTAssertFalse(model.settings.preventSleep)
        model.protectLocked = true
        model.sleepMode = .off
        model.cycleSleep()
        XCTAssertEqual(model.sleepMode, .always)
        XCTAssertEqual(saved, [.always])

        model.protectLocked = false
        model.sleepMode = .off
        XCTAssertFalse(model.settings.keepAwake)
        XCTAssertFalse(model.settings.preventSleep)
        model.sleepMode = .smart
        XCTAssertTrue(model.settings.preventSleep)
        model.cycleSleep()
        model.cycleSleep()
        model.cycleSleep()
        XCTAssertEqual(saved, [.always, .off, .smart, .off, .always, .smart])
        XCTAssertEqual(model.sleepMode, .smart)
    }

    func testTrayActivityPulseDefaultsOnAndPreservesLegacyKey() throws {
        XCTAssertTrue(AppSettings().trayActivityPulse)

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(#"{"preventSleep":false}"#.utf8).write(to: url)
        XCTAssertTrue(SettingsStore.load(from: url).trayActivityPulse)

        try Data(#"{"preventSleep":false,"trayTransferPulse":false}"#.utf8).write(to: url)
        var settings = SettingsStore.load(from: url)
        XCTAssertFalse(settings.preventSleep)
        XCTAssertFalse(settings.trayActivityPulse)

        settings.preventSleep = true
        SettingsStore.save(settings, to: url)
        let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(saved["trayTransferPulse"] as? Bool, false)
        XCTAssertNil(saved["trayActivityPulse"])
        let reloaded = SettingsStore.load(from: url)
        XCTAssertFalse(reloaded.trayActivityPulse)
        XCTAssertTrue(reloaded.preventSleep)
    }

    func testTrayOperationRingDefaultsOnForNewAndLegacySettings() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertTrue(SettingsStore.load(from: url).trayOperationRing)

        try Data(#"{"trayTransferPulse":false}"#.utf8).write(to: url)
        let settings = SettingsStore.load(from: url)
        XCTAssertFalse(settings.trayActivityPulse)
        XCTAssertTrue(settings.trayOperationRing)
    }

    func testTrayOperationRingPersistsIndependentlyOfActivityPulse() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        for (ring, pulse) in [(false, true), (true, false), (false, false), (true, true)] {
            var settings = AppSettings()
            settings.trayOperationRing = ring
            settings.trayActivityPulse = pulse
            SettingsStore.save(settings, to: url)

            let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            XCTAssertEqual(saved["trayOperationRing"] as? Bool, ring)
            XCTAssertEqual(saved["trayTransferPulse"] as? Bool, pulse)
            let reloaded = SettingsStore.load(from: url)
            XCTAssertEqual(reloaded.trayOperationRing, ring)
            XCTAssertEqual(reloaded.trayActivityPulse, pulse)
        }
    }

    func testRestoreSuccessFollowsLanguageChanges() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let params = ["name": "toshiba 32"]
        let chinese = "卷“toshiba 32”已还原为只读模式"

        L10n.apply(.zhCN)
        XCTAssertEqual(L10n.t("messages.restoreSuccess", params), chinese)
        L10n.apply(.en)
        XCTAssertEqual(L10n.t("messages.restoreSuccess", params), "“toshiba 32” was restored to read-only mode")
        L10n.apply(.zhCN)
        XCTAssertEqual(L10n.t("messages.restoreSuccess", params), chinese)
    }

    func testDeviceSuccessHintsPreserveVolumeAndBackendInEveryLanguage() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let volume = ["name": "toshiba 32"]
        let fsKit = ["name": "toshiba 32", "backend": "FSKit (NigateNTFS)"]
        let cases = [
            "messages.mountSuccess": volume,
            "messages.fsKitMountReadOnlySuccess": fsKit,
            "messages.fsKitMountReadWriteSuccess": fsKit,
            "messages.unmountSuccess": volume,
            "messages.ejectSuccess": volume,
            "messages.deviceDisconnected": volume,
            "messages.restoreSuccess": volume,
            "messages.repairSuccess": volume,
            "messages.renameSuccess": ["name": "toshiba 32", "newName": "Archive 01"],
            "messages.formatSuccess": ["name": "Archive 01"]
        ]
        L10n.apply(.zhCN)
        let chinese = Dictionary(uniqueKeysWithValues: cases.map { key, params in
            (key, L10n.t(key, params))
        })
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            for (key, params) in cases {
                let hint = L10n.t(key, params)
                for value in params.values {
                    XCTAssertTrue(hint.contains(value), "\(language) \(key): \(hint)")
                }
                XCTAssertFalse(hint.contains("{"), "\(language) \(key): \(hint)")
                if language != .zhCN {
                    XCTAssertNotEqual(hint, chinese[key], "\(language) \(key)")
                }
            }
            XCTAssertNotEqual(L10n.t("messages.fsKitMountReadOnlySuccess", fsKit),
                              L10n.t("messages.fsKitMountReadWriteSuccess", fsKit), "\(language)")
        }
    }

    func testFSKitDependencyCardReflectsOnlyConfirmedStatus() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        L10n.apply(.zhCN)
        var d = DependencyStatus()
        XCTAssertEqual(FSKitDependencyPresentation(d).status, L10n.t("dependencies.detecting"))
        d.isProbed = true
        XCTAssertEqual(FSKitDependencyPresentation(d).status, "系统不支持")
        d.fsKitSupported = true
        let states: [(NigateFSKitControlPlaneDiagnostic, String)] = [
            (.extensionNotBundled, "此版本未提供"), (.extensionNotRegistered, "未检测到扩展"),
            (.moduleEntitlementMissing, "缺少签名授权"), (.extensionDisabled, "尚未启用"),
            (.moduleSignatureUnverified, "暂不可用"), (.controlPlaneUnavailable, "暂不可用")
        ]
        for (diagnostic, label) in states {
            d.fsKitDiagnostic = diagnostic
            let card = FSKitDependencyPresentation(d)
            XCTAssertEqual(card.status, label)
            XCTAssertTrue(card.note.hasSuffix(L10n.t("dependencies.fsKit.defaultNote")))
            XCTAssertEqual(card.note.contains(L10n.t("dependencies.fsKit.notBundledNote")), diagnostic == .extensionNotBundled)
            XCTAssertEqual(card.note.contains(L10n.t("dependencies.fsKit.disabledNote")), diagnostic == .extensionDisabled)
            XCTAssertEqual(card.note.contains(L10n.t("dependencies.fsKit.buildNote")),
                           [.extensionNotBundled, .extensionNotRegistered, .moduleEntitlementMissing].contains(diagnostic))
        }
        d.fsKitDiagnostic = nil
        d.fsKitControlPlaneAvailable = true
        let ready = FSKitDependencyPresentation(d)
        XCTAssertEqual(ready.status, "可用")
        XCTAssertEqual(ready.note, L10n.t("dependencies.fsKit.defaultNote"))
    }

    func testFSKitSigningNoticesInEveryLanguage() throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            let name = language.rawValue
            let url = try XCTUnwrap(L10n.resource("Locales/\(name).json"))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            let settings = try XCTUnwrap(json["settings"] as? [String: Any], name)
            let dependencies = try XCTUnwrap(json["dependencies"] as? [String: Any], name)
            let fsKit = try XCTUnwrap(dependencies["fsKit"] as? [String: Any], name)
            let hint = try XCTUnwrap(settings["fsKitSigningUnavailable"] as? String, name)
            let localLabel = try XCTUnwrap(fsKit["developerGuide"] as? String, name)
            let onlineLabel = try XCTUnwrap(fsKit["developerGuideOnGitHub"] as? String, name)
            XCTAssertFalse(localLabel.isEmpty || localLabel.contains("GitHub"), name)
            XCTAssertTrue(onlineLabel.contains("GitHub"), name)
            for key in ["notBundledNote", "disabledNote", "statusNotBundled", "statusUnsupported",
                        "statusReady", "statusNotDetected", "statusDisabled", "statusMissingEntitlement", "statusUnavailable"] {
                XCTAssertFalse(try XCTUnwrap(fsKit[key] as? String, "\(name) \(key)").isEmpty, name)
            }
            let buildNote = try XCTUnwrap(fsKit["buildNote"] as? String, name)
            XCTAssertTrue(buildNote.contains("Apple") && buildNote.contains("FSKit"), name)
            let defaultNote = try XCTUnwrap(fsKit["defaultNote"] as? String, name)
            let emphasis = try AttributedString(markdown: defaultNote)
            XCTAssertTrue(emphasis.runs.contains { run in
                run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true &&
                    String(emphasis[run.range].characters).contains("NTFS")
            }, name)
            let anchor = try XCTUnwrap(fsKit["developerAnchor"] as? String, name)
            let online = try XCTUnwrap(FSKitDependencyPresentation.onlineGuideURL, name)
            XCTAssertEqual(online.lastPathComponent, "help.\(name).md", name)
            XCTAssertEqual(online.fragment(percentEncoded: false), String(anchor.dropFirst()), name)
            let guide = L10n.helpMarkdown()
            let blocks = HelpMarkdownParser.parse(guide)
            let target = try XCTUnwrap(HelpHeadingAnchors(blocks: blocks).resolve(anchor), name)
            let heading = try XCTUnwrap(HelpMarkdownIndex.headings(in: blocks).first { $0.blockID == target.blockID }, name)
            XCTAssertEqual(heading.level, 4, name)
            XCTAssertTrue(heading.title.contains("FSKit"), name)
            let discussion = try XCTUnwrap(guide.components(separatedBy: heading.title).last, name)
            for term in ["FSKIT_RESTRICTED_ENTITLEMENTS=1 macos/Scripts/build.sh", "/Applications", "Contents/Extensions",
                         "pluginkit -m -v -p com.apple.fskit.fsmodule | grep -i nigate", "Developer ID"] {
                XCTAssertTrue(discussion.contains(term), "\(name) \(term)")
            }
            let excluded = try XCTUnwrap(fsKit["diagnosticExtensionNotBundled"] as? String, name)
            let diagnostic = try XCTUnwrap(fsKit["diagnosticModuleEntitlementMissing"] as? String, name)
            for product in ["FSKit", "ntfs-3g", "macFUSE"] {
                XCTAssertTrue(excluded.contains(product), name)
                XCTAssertTrue(hint.contains(product), name)
            }
            XCTAssertTrue(discussion.contains("FSKit"), name)
            XCTAssertTrue(discussion.contains("Apple Developer Program"), name)
            let links = try AttributedString(markdown: discussion).runs.compactMap(\.link)
            XCTAssertTrue(links.contains {
                $0.absoluteString == "https://github.com/HuanchuanTech/xntfs/issues/8#issuecomment-6810632539"
            }, "\(name) FSKit signing discussion link")
            XCTAssertFalse(hint.contains(FSKitControlPlaneService.moduleEntitlement), name)
            XCTAssertTrue(diagnostic.contains(FSKitControlPlaneService.moduleEntitlement), name)
        }
    }

    func testFSKitMountFailureHintsUseOnlyVolumeNameInEveryLanguage() throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let name = "toshiba 32"
        let cases = [("fsKitMountReadOnlyFallback", "macOS"), ("fsKitMountUnverified", "NigateNTFS")]

        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            let url = try XCTUnwrap(L10n.resource("Locales/\(language.rawValue).json"))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            let messages = try XCTUnwrap(json["messages"] as? [String: Any])
            for (key, product) in cases {
                let context = "\(language): messages.\(key)"
                let template = try XCTUnwrap(messages[key] as? String, context)
                let placeholders = template.matches(of: /\{\w+\}/).map { String($0.output) }
                XCTAssertEqual(placeholders, ["{name}"], context)
                let hint = L10n.t("messages.\(key)", ["name": name])
                XCTAssertEqual(hint, template.replacingOccurrences(of: "{name}", with: name), context)
                XCTAssertTrue(hint.contains(product), context)
            }
        }
    }

    func testDynamicIslandHintsDefaultsOnForNewAndLegacySettings() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertTrue(SettingsStore.load(from: url).dynamicIslandHints)

        try Data(#"{"trayOperationRing":false,"trayTransferPulse":false}"#.utf8).write(to: url)
        let settings = SettingsStore.load(from: url)
        XCTAssertFalse(settings.trayOperationRing)
        XCTAssertFalse(settings.trayActivityPulse)
        XCTAssertTrue(settings.dynamicIslandHints)
    }

    func testDynamicIslandHintsPersistsIndependentlyOfTraySettings() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        var settings = AppSettings()
        settings.trayOperationRing = true
        settings.trayActivityPulse = false
        for enabled in [false, true] {
            settings.dynamicIslandHints = enabled
            SettingsStore.save(settings, to: url)

            let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            XCTAssertEqual(saved["dynamicIslandHints"] as? Bool, enabled)
            settings = SettingsStore.load(from: url)
            XCTAssertEqual(settings.dynamicIslandHints, enabled)
            XCTAssertTrue(settings.trayOperationRing)
            XCTAssertFalse(settings.trayActivityPulse)
        }
    }

    func testDynamicIslandCancellationHintsDefaultOffForNewAndLegacySettings() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertFalse(AppSettings().dynamicIslandCancellationHints)
        XCTAssertFalse(SettingsStore.load(from: url).dynamicIslandCancellationHints)

        for enabled in [true, false] {
            try Data(#"{"dynamicIslandHints":\#(enabled)}"#.utf8).write(to: url)
            let settings = SettingsStore.load(from: url)
            XCTAssertEqual(settings.dynamicIslandHints, enabled)
            XCTAssertFalse(settings.dynamicIslandCancellationHints)
        }
    }

    func testDynamicIslandCancellationHintsPersistIndependentlyOfMainToggle() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        var settings = AppSettings()
        for cancellations in [true, false] {
            settings.dynamicIslandCancellationHints = cancellations
            for enabled in [true, false, true] {
                settings.dynamicIslandHints = enabled
                SettingsStore.save(settings, to: url)

                let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
                XCTAssertEqual(saved["dynamicIslandCancellationHints"] as? Bool, cancellations)
                settings = SettingsStore.load(from: url)
                XCTAssertEqual(settings.dynamicIslandHints, enabled)
                XCTAssertEqual(settings.dynamicIslandCancellationHints, cancellations)
            }
        }
    }

    func testDynamicIslandCancellationHintsAreLocalizedInEveryLanguage() throws {
        for language in AppLanguage.allCases where language != .system {
            let url = try XCTUnwrap(L10n.resource("Locales/\(language.rawValue).json"))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            let settings = try XCTUnwrap(json["settings"] as? [String: Any])
            for key in ["dynamicIslandCancellationHints", "dynamicIslandCancellationHintsDesc"] {
                let text = try XCTUnwrap(settings[key] as? String, "\(language): \(key)")
                XCTAssertFalse(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(language): \(key)")
            }
        }
    }

    @MainActor
    func testTrayPulseKeepsIconVisibleAndPassesClicksThrough() throws {
        let shade = TrayPulseShade(frame: NSRect(x: 0, y: 0, width: 22, height: 22))
        shade.start()
        let pulse = try XCTUnwrap(shade.layer?.animation(forKey: TrayPulseShade.animationKey) as? CABasicAnimation)
        XCTAssertEqual(pulse.keyPath, "opacity")
        XCTAssertTrue(pulse.autoreverses)
        let light = try XCTUnwrap(pulse.fromValue as? NSNumber).doubleValue
        let dark = try XCTUnwrap(pulse.toValue as? NSNumber).doubleValue
        XCTAssertEqual(light, 0)
        XCTAssertGreaterThan(dark, light)
        XCTAssertLessThan(dark, 1)
        shade.layer?.removeAnimation(forKey: TrayPulseShade.animationKey)
        shade.start(fromWhite: true)
        let fromWhite = try XCTUnwrap(shade.layer?.animation(forKey: TrayPulseShade.animationKey) as? CABasicAnimation)
        XCTAssertEqual(try XCTUnwrap(fromWhite.toValue as? NSNumber).doubleValue, 1)
        XCTAssertNil(shade.hitTest(NSPoint(x: 11, y: 11)))
    }

    func testPaneActionTitlesUseEnglishExceptInChinese() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let keys = [
            "dependencies.openTerminal", "dependencies.autoInstall",
            "dependencies.openFileSystemExtensions", "dependencies.checkButton",
            "devices.refreshDevices", "devices.mountAllDevices", "devices.mountAll",
            "devices.restoreAllReadOnly", "devices.unmountAll", "devices.ejectAll"
        ]
        L10n.apply(.en)
        let english = keys.map { key -> String in
            switch key {
            case "devices.mountAll": return "All Writable"
            case "devices.restoreAllReadOnly": return "All Read-Only"
            default: return L10n.t(key)
            }
        }
        XCTAssertEqual(L10n.t("devices.mountAll"), "Make All Writable")
        XCTAssertEqual(L10n.t("devices.restoreAllReadOnly"), "Make All Read-Only")
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            let localized = keys.map { L10n.t($0) }
            let expected = language == .zhCN || language == .zhTW ? localized : english
            XCTAssertEqual(keys.map { L10n.paneActionTitle($0) }, expected, language.rawValue)
            XCTAssertEqual(keys.map { L10n.t($0) }, localized, language.rawValue)
            XCTAssertTrue(Set(keys).isDisjoint(with: expected), language.rawValue)
        }
    }

    func testPreferredLanguages() {
        XCTAssertEqual(L10n.systemLanguage(for: "ko"), .ko)
        XCTAssertEqual(L10n.systemLanguage(for: "ko-KR"), .ko)
        XCTAssertEqual(L10n.systemLanguage(for: "ru-RU"), .ru)
        XCTAssertEqual(L10n.systemLanguage(for: "uk-UA"), .uk)
        XCTAssertEqual(L10n.systemLanguage(for: "es-MX"), .esMX)
        XCTAssertEqual(L10n.systemLanguage(for: "pt-BR"), .ptBR)
        XCTAssertEqual(L10n.systemLanguage(for: "fr-FR"), .fr)
        XCTAssertEqual(L10n.systemLanguage(for: "fr-CA"), .fr)
        XCTAssertEqual(L10n.systemLanguage(for: "es"), .esMX)
        XCTAssertEqual(L10n.systemLanguage(for: "pt"), .ptBR)
        XCTAssertEqual(L10n.systemLanguage(for: "en-GB"), .en)
        XCTAssertEqual(L10n.systemLanguage(for: "zh-TW"), .zhTW)
        XCTAssertEqual(L10n.systemLanguage(for: "zh-Hant-HK"), .zhTW)
        XCTAssertEqual(L10n.systemLanguage(for: "zh-Hans-CN"), .zhCN)
    }

    @MainActor
    func testMenuIconsFillSameCircle() async throws {
        for language in AppLanguage.allCases {
            let icon = try XCTUnwrap(language.menuIcon, language.rawValue)
            XCTAssertFalse(icon.isTemplate)
            XCTAssertEqual(icon.size, NSSize(width: 16, height: 16))
            // 只比较画布大小无法发现 SVG 内部的透明留白。
            let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 32, pixelsHigh: 32,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
            let context = try XCTUnwrap(NSGraphicsContext(bitmapImageRep: bitmap))
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            icon.draw(in: NSRect(x: 0, y: 0, width: 32, height: 32))
            NSGraphicsContext.restoreGraphicsState()
            for (x, y) in [(0, 16), (16, 0), (31, 16), (16, 31)] {
                XCTAssertGreaterThan(try XCTUnwrap(bitmap.colorAt(x: x, y: y)).alphaComponent, 0.5, language.rawValue)
            }
            XCTAssertLessThan(try XCTUnwrap(bitmap.colorAt(x: 0, y: 0)).alphaComponent, 0.1, language.rawValue)
        }
    }

    func testNewTranslationsCoverEnglishKeysAndPlaceholders() throws {
        func strings(_ language: AppLanguage) throws -> [String: String] {
            let url = try XCTUnwrap(L10n.resource("Locales/\(language.rawValue).json"))
            let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
            var result: [String: String] = [:]
            func collect(_ value: Any, key: String) throws {
                if let group = value as? [String: Any] {
                    for (name, text) in group {
                        try collect(text, key: key.isEmpty ? name : "\(key).\(name)")
                    }
                } else {
                    result[key] = try XCTUnwrap(value as? String, key)
                }
            }
            try collect(json, key: "")
            return result
        }
        func placeholders(_ text: String) -> [String] {
            text.matches(of: /\{\w+\}/).map { String($0.output) }.sorted()
        }
        let reference = try strings(.en)
        for language in [AppLanguage.ru, .uk, .esMX, .ptBR, .fr, .ko] {
            let translated = try strings(language)
            XCTAssertEqual(reference.keys.sorted(), translated.keys.sorted())
            for (key, text) in reference {
                let value = try XCTUnwrap(translated[key], key)
                XCTAssertEqual(placeholders(value), placeholders(text), "\(language): \(key)")
                if key.hasPrefix("settings.languages."), key != "settings.languages.system" {
                    XCTAssertEqual(value, text)
                }
            }
            XCTAssertNotNil(L10n.resource("Help/help.\(language.rawValue).md"))
        }
    }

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
