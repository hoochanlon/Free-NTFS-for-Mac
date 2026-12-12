import SwiftUI
import XCTest
@testable import Nigate

final class LanguageSettingsTests: XCTestCase {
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

    func testTrayTransferPulseDefaultsOnForLegacySettingsAndPersistsFalse() throws {
        XCTAssertTrue(AppSettings().trayTransferPulse)

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(#"{"preventSleep":false}"#.utf8).write(to: url)

        var settings = SettingsStore.load(from: url)
        XCTAssertFalse(settings.preventSleep)
        XCTAssertTrue(settings.trayTransferPulse)

        settings.preventSleep = true
        settings.trayTransferPulse = false
        SettingsStore.save(settings, to: url)
        let reloaded = SettingsStore.load(from: url)
        XCTAssertFalse(reloaded.trayTransferPulse)
        XCTAssertTrue(reloaded.preventSleep)
    }

    func testTrayStatusDotBlinkIsDiscreteOnOff() throws {
        XCTAssertGreaterThanOrEqual(TrayStatusDotBlink.interval, 0.08)
        XCTAssertLessThanOrEqual(TrayStatusDotBlink.interval, 0.16)
        XCTAssertTrue(TrayStatusDotBlink.isLit(active: false, tick: 1))
        XCTAssertTrue(TrayStatusDotBlink.isLit(active: false, tick: 2))
        XCTAssertTrue(TrayStatusDotBlink.isLit(active: true, tick: 0))
        XCTAssertFalse(TrayStatusDotBlink.isLit(active: true, tick: 1))
        XCTAssertTrue(TrayStatusDotBlink.isLit(active: true, tick: 2))
        let on = try XCTUnwrap(TrayStatusDotBlink.lensColor(.systemGreen, lit: true).usingColorSpace(.deviceRGB))
        let off = try XCTUnwrap(TrayStatusDotBlink.lensColor(.systemGreen, lit: false).usingColorSpace(.deviceRGB))
        XCTAssertEqual(on.alphaComponent, 1, accuracy: 0.01)
        XCTAssertEqual(off.alphaComponent, 1, accuracy: 0.01)
        XCTAssertGreaterThan(on.brightnessComponent, off.brightnessComponent + 0.2)
        let redOn = try XCTUnwrap(TrayStatusDotBlink.lensColor(.systemRed, lit: true).usingColorSpace(.deviceRGB))
        let redOff = try XCTUnwrap(TrayStatusDotBlink.lensColor(.systemRed, lit: false).usingColorSpace(.deviceRGB))
        XCTAssertEqual(redOn.alphaComponent, 1, accuracy: 0.01)
        XCTAssertEqual(redOff.alphaComponent, 1, accuracy: 0.01)
        XCTAssertGreaterThan(redOn.brightnessComponent, redOff.brightnessComponent + 0.2)
        XCTAssertGreaterThan(redOn.redComponent, redOn.greenComponent)
    }

    func testPreferredLanguages() {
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
        for language in [AppLanguage.ru, .uk, .esMX, .ptBR, .fr] {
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
        func buttons(_ view: NSView) -> [NSPopUpButton] {
            if let button = view as? NSPopUpButton { return [button] }
            return view.subviews.flatMap { buttons($0) }
        }
        let popup = try XCTUnwrap(buttons(host).first)
        let options = popup.itemArray.filter { !$0.isHidden }
        XCTAssertEqual(options.map(\.title), [
            "跟随系统", "简体中文", "繁體中文", "日本語", "English", "Deutsch",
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
        for (title, language) in [("Українська", AppLanguage.uk), ("Español", .esMX), ("Português", .ptBR), ("Français", .fr)] {
            popup.selectItem(withTitle: title)
            popup.sendAction(popup.action, to: popup.target)
            XCTAssertEqual(current, language)
        }
    }
}
