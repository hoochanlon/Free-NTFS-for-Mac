import XCTest
@testable import Nigate

@MainActor
final class DeviceActionCancellationTests: XCTestCase {
    private func device(_ disk: String = "disk901s1", mounted: Bool = true, writable: Bool = false) -> NTFSDevice {
        NTFSDevice(
            disk: disk, devicePath: "/mock/\(disk)", volume: mounted ? "/mock/Example" : "",
            volumeName: "Example", volumeUuid: nil, isReadOnly: mounted && !writable,
            options: mounted && !writable ? "read-only" : "", isMounted: mounted, isUnmounted: !mounted,
            canFormat: true, capacity: nil
        )
    }

    // 只构造弹窗数据；确认回调使用计数器，不打开窗口或执行设备操作。
    private func withModel(_ language: AppLanguage, _ body: @MainActor (AppModel) throws -> Void) rethrows {
        var settings = AppSettings(language: language)
        settings.dynamicIslandHints = true
        settings.dynamicIslandCancellationHints = true
        try withModel(settings: settings, body)
    }

    private func withModel(settings: AppSettings, _ body: @MainActor (AppModel) throws -> Void) rethrows {
        let original = L10n.language
        defer { L10n.apply(original) }
        let model = AppModel(settings: settings, saveSettings: { _ in })
        try body(model)
    }

    func testCancellationHintsRequireBothSwitchesAndPreserveExistingToast() {
        withModel(settings: AppSettings(language: .en)) { model in
            model.renameDevice = device()
            model.cancelRename()
            XCTAssertNil(model.renameDevice)
            XCTAssertNil(model.toast)

            model.showToast("existing")
            model.showCancelledAction("Rename")
            XCTAssertEqual(model.toast, "existing")

            model.settings.dynamicIslandHints = false
            model.settings.dynamicIslandCancellationHints = true
            model.showCancelledAction("Rename")
            XCTAssertEqual(model.toast, "existing")

            model.settings.dynamicIslandHints = true
            model.showCancelledAction("Rename")
            XCTAssertEqual(model.toast, "“Rename” cancelled")
        }
    }

    func testFullyCancelledBatchRequiresBothSwitchesAndPreservesPendingResult() {
        withModel(settings: AppSettings(language: .en)) { model in
            let batch = AppModel.BatchNotice(id: UUID(), title: "Mount", names: ["A", "B"])
            model.publishBatchResult(batch, succeeded: 0, cancelled: 2)
            XCTAssertNil(model.islandBatchResult)

            model.islandBatchResult = "pending"
            model.publishBatchResult(batch, succeeded: 0, cancelled: 2)
            XCTAssertEqual(model.islandBatchResult, "pending")

            model.settings.dynamicIslandHints = false
            model.settings.dynamicIslandCancellationHints = true
            model.publishBatchResult(batch, succeeded: 0, cancelled: 2)
            XCTAssertEqual(model.islandBatchResult, "pending")
            model.publishBatchResult(batch, succeeded: 2, cancelled: 0)
            XCTAssertEqual(model.islandBatchResult, "pending")

            model.settings.dynamicIslandHints = true
            model.publishBatchResult(batch, succeeded: 0, cancelled: 2)
            XCTAssertEqual(model.islandBatchResult, "“Mount” cancelled")
        }
    }

    func testDefaultHintsKeepPartialFailedAndSuccessfulBatchResults() {
        withModel(settings: AppSettings(language: .en)) { model in
            let batch = AppModel.BatchNotice(id: UUID(), title: "Mount", names: ["A", "B"])
            model.publishBatchResult(batch, succeeded: 1, cancelled: 1)
            XCTAssertEqual(model.islandBatchResult, "Mount · ⚠︎ 1/2")
            model.publishBatchResult(batch, succeeded: 0, cancelled: 1)
            XCTAssertEqual(model.islandBatchResult, "Mount · ⚠︎ 0/2")
            model.publishBatchResult(batch, succeeded: 2, cancelled: 0)
            XCTAssertEqual(model.islandBatchResult, "Mount · ✓ 2/2")
            model.publishBatchResult(batch, succeeded: 0, cancelled: 0)
            XCTAssertEqual(model.islandBatchResult, "Mount · ⚠︎ 0/2")
        }
    }

    func testDeviceCancellationUsesButtonNotPromptOrConfirmationTitle() {
        withModel(.zhCN) { model in
            let cases: [(DeviceAction, String)] = [
                (.eject, "推出"), (.repair, "修复"), (.format, "格式化")
            ]
            for (action, title) in cases {
                let target = device()
                model.windowConfirm = WindowConfirm(deviceAction: action, on: target, devices: [target]) {
                    XCTFail("取消不应执行 \(action)")
                }
                XCTAssertEqual(model.operationRing.actions, [action])
                XCTAssertTrue(model.operationRing.isInteractive)
                XCTAssertNil(model.progressHint)
                model.cancelWindowConfirm()
                XCTAssertTrue(model.operationRing.actions.isEmpty)
                XCTAssertNil(model.windowConfirm)
                XCTAssertEqual(model.toast, "已取消「\(title)」")
                XCTAssertNil(model.progressHint)
            }
        }
    }

    func testRepairCancelledBeforeAuthorizationLeavesSettingsAndProgressUntouched() {
        let original = L10n.language
        defer { L10n.apply(original) }
        let settings = AppSettings()
        let model = AppModel(settings: settings, saveSettings: { _ in XCTFail("取消修复不应保存偏好") })
        let repair = model.deviceExecutionChanged(.repair, on: device())
        XCTAssertEqual(model.settings, settings)
        XCTAssertNil(model.progressHint)
        XCTAssertTrue(model.operationRing.actions.isEmpty)

        repair(false)
        XCTAssertEqual(model.settings, settings)
        XCTAssertNil(model.bottomProgress.publishedKind)
        XCTAssertNil(model.progressHint)
        XCTAssertTrue(model.operationRing.actions.isEmpty)
    }

    func testRepairPersistsManualReadOnlyOnceWhenExecutionStarts() throws {
        let original = L10n.language
        defer { L10n.apply(original) }
        var saved: [AppSettings] = []
        let model = AppModel(settings: AppSettings(), saveSettings: { saved.append($0) })
        var target = device(writable: true)
        target.volumeUuid = "repair-volume"
        let repair = model.deviceExecutionChanged(.repair, on: target)
        XCTAssertTrue(saved.isEmpty)
        repair(true)
        let persisted = try XCTUnwrap(saved.first)
        XCTAssertTrue(AutoMount.isManuallyReadOnly(target, settings: persisted))
        repair(true)
        repair(false)
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(model.settings, persisted)

        // 只用保存的偏好，不依赖当前会话的冷却时间或原盘号。
        var reconnected = device("disk902s1")
        reconnected.volumeUuid = target.volumeUuid
        func targets(_ settings: AppSettings) -> [NTFSDevice] {
            AutoMount.targets(devices: [reconnected], settings: settings, attempted: [],
                              cooldown: [:], inProgress: [], explicit: true)
        }
        XCTAssertEqual(targets(AppSettings()), [reconnected])
        XCTAssertTrue(targets(persisted).isEmpty)
    }

    func testAcceptAndDismissNeverReportCancellation() throws {
        try withModel(.en) { model in
            var runs = 0
            let target = device()
            let confirm = try XCTUnwrap(WindowConfirm(deviceAction: .format, on: target, devices: [target]) {
                runs += 1
            })
            model.windowConfirm = confirm
            model.acceptWindowConfirm()
            XCTAssertNil(model.windowConfirm)
            XCTAssertEqual(runs, 1)
            XCTAssertNil(model.toast)

            model.windowConfirm = confirm
            model.dismissWindowConfirm()
            XCTAssertNil(model.windowConfirm)
            model.cancelWindowConfirm()
            XCTAssertEqual(runs, 1)
            XCTAssertNil(model.toast)
        }
    }

    func testBatchCancellationPreservesBothMountButtonTitles() throws {
        try withModel(.en) { model in
            let targets = [device(), device("disk902s1", mounted: false)]
            let batch = try XCTUnwrap(DeviceBatch(.mount, devices: targets))
            XCTAssertTrue(batch.requiresConfirmation(enabled: true))
            for key in ["devices.mountAllDevices", "devices.mountAll"] {
                let title = L10n.t(key)
                model.windowConfirm = WindowConfirm(batch: batch, title: title, symbol: "externaldrive") {
                    XCTFail("取消不应执行批量操作")
                }
                XCTAssertEqual(model.operationRing.actions, [.mount])
                XCTAssertNil(model.progressHint)
                model.cancelWindowConfirm()
                XCTAssertTrue(model.operationRing.actions.isEmpty)
                XCTAssertNil(model.windowConfirm)
                XCTAssertEqual(model.toast, "“\(title)” cancelled")
            }
        }
    }

    func testBatchAcceptanceOnlyExecutesCallbackOnce() throws {
        try withModel(.en) { model in
            var runs = 0
            let batch = try XCTUnwrap(DeviceBatch(.eject, devices: [device(), device("disk902s1")]))
            model.windowConfirm = WindowConfirm(batch: batch, title: L10n.t("devices.ejectAll"), symbol: "eject") {
                runs += 1
            }
            model.acceptWindowConfirm()
            model.acceptWindowConfirm()
            XCTAssertNil(model.windowConfirm)
            XCTAssertEqual(runs, 1)
            XCTAssertNil(model.toast)
        }
    }

    func testOnlyExplicitRenameCancellationShowsToast() {
        withModel(.en) { model in
            model.renameDevice = device()
            XCTAssertEqual(model.operationRing.actions, [.rename])
            XCTAssertNil(model.progressHint)
            model.renameDevice = nil
            XCTAssertTrue(model.operationRing.actions.isEmpty)
            model.cancelRename()
            XCTAssertNil(model.toast)

            model.renameDevice = device()
            model.cancelRename()
            XCTAssertTrue(model.operationRing.actions.isEmpty)
            XCTAssertNil(model.renameDevice)
            XCTAssertEqual(model.toast, "“Rename” cancelled")
        }
    }

    func testSettingsConfirmationDoesNotOptIn() {
        withModel(.en) { model in
            model.toast = "existing"
            model.windowConfirm = WindowConfirm(
                title: L10n.t("settings.commandLineTool.title"), message: "", symbol: "terminal",
                critical: false, confirmTitle: L10n.t("dialog.confirm"), action: { XCTFail("不应执行设置操作") }
            )
            XCTAssertTrue(model.operationRing.actions.isEmpty)
            model.cancelWindowConfirm()
            XCTAssertNil(model.windowConfirm)
            XCTAssertEqual(model.toast, "existing")
            model.quitConfirmOpen = true
            XCTAssertTrue(model.operationRing.actions.isEmpty)
        }
    }

    func testRingGroupsSameActionAcrossOwnersAndIncludesRenamePrompt() {
        withModel(.en) { model in
            let first = UUID(), second = UUID()
            model.beginInteractiveAction(.repair, owner: first)
            model.beginInteractiveAction(.repair, owner: second)
            XCTAssertEqual(model.operationRing.actions, [.repair])
            model.renameDevice = device()
            XCTAssertEqual(model.operationRing.actions, [.repair, .rename])
            model.endInteractiveAction(owner: first)
            XCTAssertEqual(model.operationRing.actions, [.repair, .rename])
            model.cancelRename()
            XCTAssertEqual(model.operationRing.actions, [.repair])
            model.endInteractiveAction(owner: second)
            XCTAssertTrue(model.operationRing.actions.isEmpty)
            XCTAssertFalse(model.operationRing.isInteractive)
        }
    }

    func testRingIncludesLowerPriorityActionsEvenWhenHintIsUnchanged() {
        withModel(.en) { model in
            let format = device(), eject = device("disk902s1")
            model.devices = [format, eject]
            model.beginProgress(.format, for: [format])
            let hint = model.progressHint
            model.beginProgress(.eject, for: [eject])
            XCTAssertEqual(model.operationRing.actions, [.format, .eject])
            XCTAssertFalse(model.operationRing.isInteractive)
            XCTAssertEqual(model.progressHint, hint)
            model.endProgress(.eject, for: eject)
            XCTAssertEqual(model.operationRing.actions, [.format])
            XCTAssertEqual(model.progressHint, hint)
            model.endProgress(.format, for: format)
            XCTAssertTrue(model.operationRing.actions.isEmpty)
        }
    }

    func testRepairProgressSurvivesReadOnlyAndMissingScansUntilExecutionEnds() {
        withModel(.en) { model in
            let target = device()
            model.devices = [target]
            let repair = model.deviceExecutionChanged(.repair, on: target)
            repair(true)
            let hint = L10n.t("messages.repairing", ["name": target.volumeName])
            XCTAssertEqual(model.progressHint, hint)
            XCTAssertEqual(model.operationRing.actions, [.repair])

            // 修复前就已只读，卸载、扫描缺行和重挂均不能代表执行结束。
            for scan in [[device(mounted: false)], [], [target]] {
                model.devices = scan
                model.publishBottomProgress()
                XCTAssertEqual(model.bottomProgress.publishedKind, .repair(names: [target.volumeName]))
                XCTAssertEqual(model.progressHint, hint)
                XCTAssertEqual(model.operationRing.actions, [.repair])
            }
            repair(false)
            XCTAssertNil(model.bottomProgress.publishedKind)
            XCTAssertNil(model.progressHint)
            XCTAssertTrue(model.operationRing.actions.isEmpty)
        }
    }

    func testReauthorizationKeepsOneRingPerTaskAndRestoresBackgroundOperation() {
        withModel(.en) { model in
            let background = UUID()
            let foreground = UUID()
            model.beginInteractiveAction(.restore, owner: background)
            let restore = model.executionProgress(.restore, on: device(writable: true))
            restore(true)
            let hint = model.progressHint
            XCTAssertNotNil(hint)

            model.beginInteractiveAction(.format, owner: foreground)
            let format = model.executionProgress(.format, on: device("disk902s1"))
            XCTAssertEqual(model.operationRing.actions, [.restore, .format])
            XCTAssertEqual(model.progressHint, hint)
            format(true)
            XCTAssertNotEqual(model.progressHint, hint)
            format(false)
            model.beginInteractiveAction(.format, owner: foreground)
            XCTAssertEqual(model.operationRing.actions, [.restore, .format])
            XCTAssertEqual(model.progressHint, hint)

            model.endInteractiveAction(owner: foreground)
            XCTAssertEqual(model.operationRing.actions, [.restore])
            restore(false)
            model.endInteractiveAction(owner: background)
            XCTAssertTrue(model.operationRing.actions.isEmpty)
            XCTAssertNil(model.progressHint)
        }
    }

    func testPasswordPromptKeepsRingUntilCancellationWithoutStartingProgress() async throws {
        let original = L10n.language
        defer { L10n.apply(original) }
        let model = AppModel(settings: AppSettings(language: .en), saveSettings: { _ in })
        let target = device()
        var previousID: UUID?
        for action in [DeviceAction.format, .mount] {
            let sheet = PasswordSheetState(title: "Mock", savePassword: false)
            let presented = expectation(description: "等待输入 \(action)")
            let cancelled = expectation(description: "取消 \(action)")
            let start: @MainActor () -> Void = {
                model.startDeviceAction(action, confirmed: action == .format) { owner in
                    do {
                        _ = try await model.requestPassword(for: action, owner: owner) {
                            presented.fulfill()
                            return sheet
                        }
                        XCTFail("模拟请求不应返回密码")
                    } catch AppError.cancelled {
                        cancelled.fulfill()
                    } catch {
                        XCTFail("取消应原样传回调用方：\(error)")
                    }
                }
            }
            if action == .format {
                model.windowConfirm = try XCTUnwrap(WindowConfirm(
                    deviceAction: action, on: target, devices: [target], perform: start
                ))
                model.acceptWindowConfirm()
                XCTAssertEqual(model.operationRing.actions, [.format])
            } else {
                start()
                XCTAssertTrue(model.operationRing.actions.isEmpty)
            }
            XCTAssertNil(model.progressHint)
            await fulfillment(of: [presented], timeout: 2)
            if let previousID { model.cancelPassword(for: previousID) }
            XCTAssertEqual(model.passwordSheet?.id, sheet.id)
            XCTAssertEqual(model.operationRing.actions, [action])
            XCTAssertTrue(model.operationRing.isInteractive)
            XCTAssertNil(model.progressHint)
            model.cancelPassword(for: sheet.id)
            await fulfillment(of: [cancelled], timeout: 2)
            XCTAssertNil(model.passwordSheet)
            XCTAssertTrue(model.operationRing.actions.isEmpty)
            XCTAssertNil(model.progressHint)
            previousID = sheet.id
        }
    }

    func testRepairMessagesUseOnlyVolumeNameInEveryLanguage() {
        let original = L10n.language
        defer { L10n.apply(original) }
        let keys = ["devices.repairConfirm", "messages.passwordDialog.repairDevice",
                    "messages.repairing", "messages.repairSuccess"]
        let name = device().volumeName
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            for key in keys {
                let context = "\(language.rawValue): \(key)"
                let text = L10n.t(key, ["name": name])
                XCTAssertTrue(text.contains(name), context)
                XCTAssertFalse(text.contains("{name}"), context)
                XCTAssertFalse(text.contains("{mode}"), context)
            }
        }
    }

    func testEveryLanguageSubstitutesLocalizedActionIncludingBothMountStates() {
        let mounted = device()
        let actions: [(DeviceAction, NTFSDevice, String)] = [
            (.mount, device(mounted: false), "devices.mountDevice"), (.mount, mounted, "devices.mount"),
            (.restore, mounted, "devices.restoreReadOnly"), (.unmount, mounted, "devices.unmount"),
            (.eject, mounted, "devices.eject"), (.repair, mounted, "devices.repair"),
            (.rename, mounted, "devices.rename"), (.format, mounted, "devices.format")
        ]
        for language in AppLanguage.allCases where language != .system {
            withModel(language) { model in
                XCTAssertNotNil(L10n.resource("Locales/\(language.rawValue).json"))
                let template = L10n.t("messages.cancelled")
                XCTAssertTrue(template.contains("{action}"), language.rawValue)
                for (action, target, key) in actions {
                    let expected = L10n.t(key)
                    let context = "\(language.rawValue): \(key)"
                    XCTAssertNotEqual(expected, key, context)
                    XCTAssertFalse(expected.isEmpty, context)
                    let title = action.localizedTitle(for: target)
                    XCTAssertEqual(title, expected, context)
                    model.showCancelledAction(title)
                    XCTAssertEqual(model.toast, template.replacingOccurrences(of: "{action}", with: expected), context)
                    XCTAssertFalse(model.toast?.contains("{action}") ?? true, context)
                }
            }
        }
    }
}
