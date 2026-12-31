import SwiftUI
import XCTest
@testable import Nigate

#if DEBUG
@MainActor
extension DeviceActionCancellationTests {
    func testAlertPreviewSamplesAreLocalizedAndDoNotRegisterDevices() {
        for language in AppLanguage.allCases where language != .system {
            withModel(language) { model in
                for key in ["dialog.previewTitle", "dialog.previewTray", "dialog.previewAgain", "menu.window",
                            "dialog.previewSyncAppearance", "dialog.previewStopSync"] {
                    XCTAssertNotEqual(L10n.t(key), key, language.rawValue)
                }
                for scenario in AlertPreviewScenario.allCases {
                    let alert = scenario.alert(using: model)
                    let context = "\(language.rawValue): \(scenario)"
                    for text in [scenario.title, alert.title, alert.message] {
                        XCTAssertFalse(text.isEmpty || text.contains("{") || text.contains("/mock/"), context)
                        XCTAssertFalse(["messages.", "settings.", "devices.", "errors.", "dependencies."].contains {
                            text.hasPrefix($0)
                        }, context)
                    }
                    model.alert = alert
                    model.dismissAlert(alert.id)
                    XCTAssertNil(model.alert, context)
                }
                XCTAssertTrue(model.devices.isEmpty)
                XCTAssertTrue(model.deviceReservations.isEmpty)
            }
        }
    }
    func testAlertSnippetsAreSeparateFromTranslatedTextAndFitBothSurfaces() {
        _ = NSApplication.shared
        let samples: [(AlertPreviewScenario, AppAlert.Snippet)] = [
            (.commandLine, .command("unalias nigate")), (.aliasRepairFailed, .path("~/.zshrc")),
            (.macFUSE, .path(FuseLibrary.installName))
        ]
        for language in AppLanguage.allCases where language != .system {
            withModel(language) { model in
                for (scenario, snippet) in samples {
                    let alert = scenario.alert(using: model)
                    let context = "\(language): \(scenario)"
                    XCTAssertEqual(alert.snippet, snippet, context)
                    XCTAssertFalse(alert.message.contains(snippet.text), context)
                    XCTAssertFalse(snippet.text.contains(where: \.isNewline), context)
                    let card = AppAlertCard(alert: alert)
                    let window = NSHostingView(rootView: card.inWindow.environmentObject(model))
                    let tray = NSHostingView(rootView: card.inTray.fixedSize().environmentObject(model))
                    XCTAssertEqual(window.fittingSize.width, 480, accuracy: 1, context)
                    XCTAssertEqual(tray.fittingSize.width, TrayLayout.width, accuracy: 1, context)
                    XCTAssertLessThan(max(window.fittingSize.height, tray.fittingSize.height), WindowLayout.minHeight, context)
                }
            }
        }
    }

    func testIslandPreviewsKeepLongTextOnOneOrTwoLines() {
        typealias Layout = RootView.NoticeLayout
        // 即使预览区缩到最窄，也不应依赖缩小字号或截断来容纳示例内容。
        let availableWidth = min(Layout.maxWidth, TrayLayout.alphabeticWidth + 64) - 2 * Layout.inset - Layout.iconSpace
        for language in AppLanguage.allCases where language != .system {
            withModel(language) { _ in
                for scenario in [IslandPreviewScenario.longSingleLine, .longMultiline] {
                    let sample = scenario.sample
                    let context = "\(language): \(scenario)"
                    let singleLine = scenario == .longSingleLine
                    let key = singleLine ? "dialog.previewLongSingleLine" : "dialog.previewLongMultiline"
                    XCTAssertNotEqual(sample.title, key, context)
                    XCTAssertEqual(sample.title, L10n.t(key), context)
                    for stage in [sample.initial, sample.result] {
                        let lines = Layout.displayText(stage.text).components(separatedBy: "\n")
                        XCTAssertEqual(lines.count, singleLine ? 1 : 2, context)
                        let longest = lines.map { Layout.width($0) }.max() ?? 0
                        XCTAssertGreaterThan(longest, 320, context)
                        XCTAssertLessThanOrEqual(longest, availableWidth, context)
                    }
                }
            }
        }
    }

    func testIslandPreviewsUseLocalizedDeviceNoticesWithoutPerformingActions() {
        for language in AppLanguage.allCases where language != .system {
            withModel(language) { model in
                for key in ["dialog.previewIsland", "dialog.previewProgress", "dialog.previewResult", "dialog.previewPlay"] {
                    XCTAssertNotEqual(L10n.t(key), key, language.rawValue)
                }
                let errors: Set<IslandPreviewScenario> = [
                    .partial, .batchFailed, .mixed, .refreshFailed, .missingDependencies, .updateFailed, .invalidRelease,
                    .skinLoadFailed, .skinImportFailed, .skinRemoveFailed, .skinRemoveSomeFailed
                ]
                let resultOnly: Set<IslandPreviewScenario> = [
                    .disconnected, .refreshFailed, .skinLoadFailed, .skinImportFailed, .skinRemoveFailed, .skinRemoveSomeFailed
                ]
                for scenario in IslandPreviewScenario.allCases {
                    let sample = scenario.sample
                    let context = "\(language): \(scenario)"
                    let isError = errors.contains(scenario)
                    XCTAssertEqual(sample.progress == nil, resultOnly.contains(scenario), context)
                    XCTAssertFalse(sample.result.isProgress, context)
                    XCTAssertEqual(sample.result.isError, isError, context)
                    XCTAssertEqual(sample.result.iconTint, isError ? .red : .mint, context)
                    XCTAssertEqual(sample.initial, isError ? sample.result : (sample.progress ?? sample.result), context)
                    if let progress = sample.progress {
                        XCTAssertFalse(progress.isError, context)
                        switch scenario {
                        case .updateFailed, .invalidRelease:
                            XCTAssertEqual(progress, .toast(AppToast(text: L10n.t("about.checkingUpdates"))), context)
                        case .missingDependencies:
                            XCTAssertTrue(progress.isProgress, context)
                            XCTAssertEqual(progress.text, L10n.t("dependencies.checking"), context)
                        default:
                            XCTAssertTrue(progress.isProgress, context)
                            XCTAssertEqual(progress.deviceKey?.phase, .progress, context)
                            XCTAssertEqual(progress.deviceKey?.identities, sample.result.deviceKey?.identities, context)
                        }
                        XCTAssertEqual(progress.isBatch, sample.result.isBatch, context)
                    }
                    for text in [sample.title, sample.progress?.text, sample.result.text].compactMap({ $0 }) {
                        XCTAssertFalse(text.isEmpty || text.contains("{") || text.contains("/mock/"), context)
                        for prefix in ["messages.", "devices.", "dependencies.", "about.", "skin."] {
                            XCTAssertFalse(text.contains(prefix), context)
                        }
                    }
                }
                let batch = IslandPreviewScenario.batch.sample
                XCTAssertTrue(batch.result.isBatch)
                XCTAssertTrue(batch.result.text.contains("2/2"))
                let partial = IslandPreviewScenario.partial.sample
                XCTAssertTrue(partial.initial.text.contains("5/6"))
                XCTAssertEqual(partial.result.detail?.items, ["Studio Backup"])
                XCTAssertEqual(partial.stages.count, 4)
                for (stage, done) in zip(partial.stages, [0, 2, 4]) {
                    XCTAssertTrue(stage.text.contains("\(done)/6"))
                }
                let grouped = IslandPreviewScenario.grouped
                XCTAssertEqual(Set(grouped).count, 15)
                for scenario in grouped {
                    let sample = scenario.sample
                    XCTAssertEqual(sample.title, L10n.t("island.\(scenario.rawValue)"))
                    XCTAssertFalse(sample.title.hasPrefix("island."))
                    for stage in sample.stages {
                        let displayed = RootView.NoticeLayout.displayText(stage, available: 360)
                        XCTAssertFalse(displayed.contains("{") || displayed.contains("island."))
                        XCTAssertLessThanOrEqual(displayed.split(separator: "\n").count, 2)
                        if stage.detail != nil, let detail = displayed.split(separator: "\n").last {
                            XCTAssertLessThanOrEqual(RootView.NoticeLayout.width(String(detail)), 360)
                        }
                    }
                }
                XCTAssertEqual(IslandPreviewScenario.sequence.sample.stages.count, 4)
                XCTAssertTrue(IslandPreviewScenario.batchFailed.sample.initial.text.contains("0/2"))
                XCTAssertEqual(IslandPreviewScenario.batchCancelled.sample.result.deviceKey?.phase, .cancelled)
                XCTAssertEqual(IslandPreviewScenario.format.sample.progress?.deviceKey?.action, .format)
                XCTAssertTrue(model.devices.isEmpty)
                XCTAssertTrue(model.deviceReservations.isEmpty)
                XCTAssertNil(model.alert)
            }
        }
    }
}
#endif
