import AppKit
import Foundation
import XCTest
@testable import Nigate

extension SkinImageStoreTests {
    func testLiteSkinComboNeedsOneContinuousMove() {
        let arrows: [UInt16] = [125, 124, 125, 124, 0]
        let letters: [UInt16] = [1, 2, 1, 2, 38]
        func play(_ codes: [UInt16], interval: TimeInterval = 0.12) -> [LiteSkinCombo.Result] {
            var combo = LiteSkinCombo()
            return codes.enumerated().map { combo.press($0.element, at: Double($0.offset) * interval) }
        }
        for move in [arrows, letters] {
            XCTAssertEqual(play(move), [.matching, .matching, .matching, .matching, .unlocked])
            XCTAssertEqual(play(move, interval: 0.2).last, .unlocked)
            XCTAssertFalse(play(move, interval: 0.21).contains(.unlocked))
            var combo = LiteSkinCombo()
            for (key, time) in zip(move, [0.0, 0.1, 0.31, 0.41, 0.51]) {
                XCTAssertNotEqual(combo.press(key, at: time), .unlocked)
            }
            XCTAssertFalse(play(Array(move.prefix(3)) + [53] + move.suffix(2)).contains(.unlocked))
            XCTAssertEqual(play(Array(move.prefix(2)) + move).last, .unlocked)
        }
        XCTAssertFalse(play([125, 124, 125, 124, 38]).contains(.unlocked))
        XCTAssertFalse(play([1, 2, 1, 2, 0]).contains(.unlocked))
    }

    #if DEBUG
    @MainActor
    func testAlertPreviewSyncsOnlyAppearanceAndNeverSavesSettings() async throws {
        let language = L10n.language
        defer { L10n.apply(language) }
        let url = try temporaryRoot().appending(component: "settings.json")
        var saved = AppSettings(language: .ja)
        saved.skinID = "iPhone 11 Green"
        saved.themeIsLight = false
        saved.confirmEject = false
        SettingsStore.save(saved, to: url)

        var initial = AlertPreviewAppearance.settings(from: url)
        XCTAssertEqual(initial.language, .system)
        XCTAssertTrue(initial.confirmEject)
        XCTAssertFalse(initial.themeIsLight)
        XCTAssertEqual(initial.skinID, saved.skinID)
        initial.language = .zhCN
        let model = AppModel(settings: initial, hasGuide: true) { _ in XCTFail("Preview must not persist settings") }
        func expectAppearance(_ saved: AppSettings) async throws {
            for _ in 0..<100 {
                if model.activeSkinID == saved.skinID, model.settings.themeIsLight == saved.themeIsLight { break }
                try await Task.sleep(for: .milliseconds(20))
            }
            XCTAssertEqual(model.activeSkinID, saved.skinID)
            XCTAssertEqual(model.settings.themeIsLight, saved.themeIsLight)
            XCTAssertEqual(model.settings.language, .zhCN)
            XCTAssertTrue(model.settings.confirmEject)
        }

        let watch = Task { await AlertPreviewAppearance.follow(true, in: model, from: url) }
        defer { watch.cancel() }
        // 先单独切换模式，再连续换肤、恢复默认、选择自定义视频。
        saved.themeIsLight = true
        SettingsStore.save(saved, to: url)
        try await expectAppearance(saved)
        for id: String? in ["Windows 11", nil, UUID().uuidString + ".mp4"] {
            saved.skinID = id
            SettingsStore.save(saved, to: url)
            try await expectAppearance(saved)
        }
        watch.cancel()
        await watch.value
        await AlertPreviewAppearance.follow(false, in: model, from: url)
        try await expectAppearance(saved)

        model.settings.skinID = "macOS Minimal White"
        model.settings.themeIsLight.toggle()
        XCTAssertEqual(SettingsStore.load(from: url).skinID, saved.skinID)
        XCTAssertEqual(SettingsStore.load(from: url).themeIsLight, saved.themeIsLight)
        saved.skinID = "Windows 11"
        SettingsStore.save(saved, to: url)
        await AlertPreviewAppearance.follow(false, in: model, from: url)
        XCTAssertEqual(model.activeSkinID, "macOS Minimal White")
        XCTAssertFalse(model.settings.themeIsLight)

        let resumed = Task { await AlertPreviewAppearance.follow(true, in: model, from: url) }
        defer { resumed.cancel() }
        try await expectAppearance(saved)
    }

    func testPreviewSkinListDoesNotCreateBackgroundsDirectory() async throws {
        let directory = try temporaryRoot().appending(component: "Backgrounds")
        let store = SkinImageStore(directory: directory)
        let ids = try? await store.customIDs(createDirectory: false)
        XCTAssertTrue(ids?.isEmpty ?? true)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }
    #endif

    func testReplacedBuiltInSkinsMigrateByPosition() throws {
        let url = try temporaryRoot().appending(component: "settings.json")
        var settings = AppSettings()
        for (old, current) in [
            ("Edge Delivery", "macOS Minimal White"),
            ("Rebecca", "iPhone 11 Green"),
            ("Edge Runner", "iPhone 11 Green"),
            ("Night City", "Windows 11")
        ] {
            settings.skinID = old
            SettingsStore.save(settings, to: url)
            XCTAssertEqual(SettingsStore.load(from: url).skinID, current, old)
        }
    }

    @MainActor
    func testLiteSkinUnlockRequiresEmptyDevicesAndSurvivesRestart() throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let url = try temporaryRoot().appending(component: "settings.json")
        try Data(#"{"skinID":"Windows 11"}"#.utf8).write(to: url)
        let lite = AppModel(settings: SettingsStore.load(from: url), hasGuide: false) {
            SettingsStore.save($0, to: url)
        }
        XCTAssertFalse(lite.hasSkins)
        lite.setTab(.devices)
        lite.beginDeviceScan()
        XCTAssertFalse(lite.canUnlockLiteSkins)
        lite.endDeviceScan(published: true)
        lite.setTab(.settings)
        lite.unlockLiteSkins()
        XCTAssertFalse(lite.hasSkins)
        lite.setTab(.devices)
        lite.aboutOpen = true
        XCTAssertFalse(lite.canUnlockLiteSkins)
        lite.aboutOpen = false
        lite.progressHint = "Busy"
        XCTAssertFalse(lite.canUnlockLiteSkins)
        lite.progressHint = nil
        XCTAssertTrue(lite.canUnlockLiteSkins)
        lite.unlockLiteSkins()
        XCTAssertTrue(lite.hasSkins)
        XCTAssertFalse(lite.canUnlockLiteSkins)
        XCTAssertEqual(lite.tab, .devices)

        let reopened = AppModel(settings: SettingsStore.load(from: url), hasGuide: false) { _ in }
        XCTAssertEqual(reopened.activeSkinID, "Windows 11")
        reopened.setTab(.skins)
        XCTAssertEqual(reopened.tab, .skins)
    }

    func testBuiltInPreviewsAreAvailableSynchronously() throws {
        for id in SkinImageStore.builtIns {
            let poster = try XCTUnwrap(SkinImageStore.builtInPreviews[id], id)
            XCTAssertEqual(poster.width, 640, id)
            XCTAssertEqual(poster.height, 360, id)
            XCTAssertTrue(SkinImageStore.builtInPreviews[id] === poster, id)
        }
    }

    @MainActor
    func testLiteUsesStaticArtworkForTheSharedVideoSlot() async throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        var settings = AppSettings()
        settings.skinID = "iPhone 11 Green"
        let lite = AppModel(settings: settings, hasGuide: false) { _ in }
        let ids = SkinImageStore.builtIns.map(lite.skinArtworkID(for:))
        XCTAssertEqual(ids, ["macOS Minimal White", "Anthem of the Heart", "Windows 11"])
        let id = try XCTUnwrap(lite.activeSkinID)
        XCTAssertEqual(id, ids[1])
        XCTAssertFalse(SkinImageStore.isVideo(id))
        let icon = try XCTUnwrap(Bundle.module.url(forResource: "skin", withExtension: "svg", subdirectory: "Icons"))
        XCTAssertNotNil(NSImage(contentsOf: icon))
        let poster = try XCTUnwrap(SkinImageStore.builtInPreviews[id])
        XCTAssertEqual(poster.width, 640)
        XCTAssertEqual(poster.height, 360)
        let store = SkinImageStore(directory: try temporaryRoot().appending(component: "Backgrounds"))
        let image = await store.image(for: id, maxPixelSize: 96)
        XCTAssertNotNil(image)
        let videoURL = await store.videoURL(for: id)
        XCTAssertNil(videoURL)

        let full = AppModel(settings: lite.settings, hasGuide: true) { _ in }
        XCTAssertEqual(full.activeSkinID, "iPhone 11 Green")
    }

    func testLegacySettingsPreserveCustomSkinFileOrder() throws {
        let url = try temporaryRoot().appending(component: "settings.json")
        try Data(#"{"skinID":"Night City"}"#.utf8).write(to: url)
        let settings = SettingsStore.load(from: url)
        let ids = ["z.mov", "b", "a.mp4"]
        XCTAssertNil(settings.customSkinOrder)
        XCTAssertEqual(settings.orderedCustomSkinIDs(ids), ids)
        XCTAssertEqual(settings.skinID, "Windows 11")
    }

    func testCustomSkinOrderRoundTripsWithImagesAndVideos() throws {
        let url = try temporaryRoot().appending(component: "settings.json")
        let image = UUID().uuidString
        let video = "\(UUID().uuidString).mp4"
        let otherVideo = "\(UUID().uuidString).mov"
        let order = [video, image, otherVideo]
        var settings = AppSettings()
        settings.skinID = image
        settings.customSkinOrder = order
        SettingsStore.save(settings, to: url)

        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(contentsOf: url))
        XCTAssertEqual(decoded.customSkinOrder, order)
        let loaded = SettingsStore.load(from: url)
        XCTAssertEqual(loaded.customSkinOrder, order)
        XCTAssertEqual(loaded.orderedCustomSkinIDs([image, otherVideo, video]), order)
        XCTAssertEqual(loaded.skinID, image)
    }

    func testCustomSkinOrderSkipsStaleAndDuplicateIDsAndAppendsNewIDs() {
        var settings = AppSettings()
        settings.customSkinOrder = ["gone", "b.mov", "a", "b.mov"]
        let ids = ["z", "a", "c.mp4", "b.mov", "z", "a"]
        XCTAssertEqual(settings.orderedCustomSkinIDs(ids), ["b.mov", "a", "z", "c.mp4"])
        XCTAssertEqual(settings.orderedCustomSkinIDs([]), [])
        XCTAssertNil(settings.skinID)
    }

    func testSkinIDPersistsAndDefaultsToOriginalSkin() throws {
        let url = try temporaryRoot().appending(component: "settings.json")
        try Data(#"{"themeIsLight":false}"#.utf8).write(to: url)
        var settings = SettingsStore.load(from: url)
        XCTAssertNil(settings.skinID)
        XCTAssertFalse(settings.themeIsLight)
        let ids: [String?] = SkinImageStore.builtIns + [UUID().uuidString, nil]
        for id in ids {
            settings.skinID = id
            SettingsStore.save(settings, to: url)
            XCTAssertEqual(SettingsStore.load(from: url), settings)
        }
        try Data(#"{"skinID":42,"themeIsLight":false}"#.utf8).write(to: url)
        let malformed = SettingsStore.load(from: url)
        XCTAssertNil(malformed.skinID)
        XCTAssertFalse(malformed.themeIsLight)
    }
}
