import Combine
import SwiftUI
import XCTest
@testable import Nigate

@MainActor
final class DeviceActionCancellationTests: XCTestCase {
    private func device(
        _ disk: String = "disk901s1", name: String = "Example", uuid: String? = nil,
        mounted: Bool = true, writable: Bool = false
    ) -> NTFSDevice {
        NTFSDevice(
            disk: disk, devicePath: "/mock/\(disk)", volume: mounted ? "/mock/\(name)" : "",
            volumeName: name, volumeUuid: uuid, isReadOnly: mounted && !writable,
            options: mounted && !writable ? "read-only" : "", isMounted: mounted, isUnmounted: !mounted,
            canFormat: true, capacity: nil
        )
    }

    // 只构造弹窗数据；确认回调使用计数器，不打开窗口或执行设备操作。
    func withModel(_ language: AppLanguage, _ body: @MainActor (AppModel) throws -> Void) rethrows {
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

    private func expected(
        _ text: String, _ action: DeviceAction, _ identities: Set<String>,
        phase: DeviceNotice.Key.Phase = .cancelled, isBatch: Bool = false, failed: Set<String> = []
    ) -> DeviceNotice.Result {
        let key = DeviceNotice.Key(action: action, identities: identities, phase: phase, failedIdentities: failed)
        let detail = text.split(separator: "\n").last.map {
            DeviceNotice.Detail(items: String($0).replacingOccurrences(of: "Failed: ", with: "").components(separatedBy: ", "),
                                failed: !failed.isEmpty)
        }
        return .init(text: text, key: key, isBatch: isBatch, detail: isBatch ? detail : nil)
    }

    private var mountBatch: DeviceNotice {
        DeviceNotice(batch: .mount, title: "Mount", targets: [
            device(name: "A", uuid: "volume-a"), device("disk902s1", name: "B", uuid: "volume-b")
        ])
    }

    func testMountTimeoutIdentifiesTheVolumeAndDoesNotReplaceOtherErrors() {
        withModel(.zhCN) { model in
            let target = device("disk4s2", name: "Untitled")
            model.devices = [target, device("disk4s3", name: "Untitled")]
            let alert = model.deviceErrorAlert(AppError.mountTimeout(seconds: 30), on: target)
            XCTAssertEqual(alert.kind, .error)
            XCTAssertEqual(alert.volume, "disk4 › Untitled (disk4s2)")
            XCTAssertEqual(alert.hints, [.closeApps, .permissions, .windows])
            XCTAssertEqual(alert.title, "读写挂载超时")
            XCTAssertTrue(alert.message.contains("30 秒"))
            model.alert = alert
            XCTAssertTrue(model.hasPresentedDialog)
            model.alert = nil
            XCTAssertFalse(model.hasPresentedDialog)

            let generic = model.deviceErrorAlert(AppError.timeout("test timeout"), on: target)
            XCTAssertEqual(generic.volume, alert.volume)
            XCTAssertTrue(generic.hints.isEmpty)
            XCTAssertEqual(generic.message, L10n.t("messages.operationTimeout"))
            let dirty = model.deviceErrorAlert(AppError.uncleanVolume, on: target)
            XCTAssertEqual(dirty.volume, alert.volume)
            XCTAssertEqual(dirty.hints, [.windows])
            XCTAssertEqual(dirty.message, L10n.t("errors.unsafeVolume"))
        }
    }

    func testLocalizedMountTimeoutFitsWindowAndTray() {
        _ = NSApplication.shared
        for language in AppLanguage.allCases where language != .system {
            withModel(language) { model in
                let target = device(name: String(repeating: "Long volume name ", count: 8))
                let alert = model.deviceErrorAlert(AppError.mountTimeout(seconds: 47), on: target)
                XCTAssertTrue(alert.message.contains("47"), language.rawValue)
                XCTAssertFalse(alert.message.contains("{seconds}"))
                for key in ["messages.operationTimeout", "messages.mountTimeout.title",
                            "messages.mountTimeout.closeApps", "messages.mountTimeout.permissions",
                            "messages.mountTimeout.windows", "dialog.ok"] {
                    XCTAssertFalse(L10n.t(key).isEmpty, "\(language): \(key)")
                    XCTAssertNotEqual(L10n.t(key), key, "\(language): \(key)")
                }
                let card = AppAlertCard(alert: alert)
                let window = NSHostingView(rootView: card.inWindow.environmentObject(model))
                let tray = NSHostingView(rootView: card.inTray.fixedSize().environmentObject(model))
                for (size, width) in [(window.fittingSize, CGFloat(480)), (tray.fittingSize, TrayLayout.width)] {
                    XCTAssertEqual(size.width, width, accuracy: 1, language.rawValue)
                    XCTAssertGreaterThan(size.height, 0)
                    XCTAssertLessThan(size.height, WindowLayout.minHeight, language.rawValue)
                }
            }
        }
    }

    func testDeviceAlertClassifiesDiagnosticsWithoutDisplayingThem() {
        withModel(.zhCN) { model in
            let target = device()
            let unknown = "stderr: /private/path\n" + String(repeating: "x", count: 5000)
            for error: Error in [AppError.failed(unknown), AppError.coded("UNKNOWN_CODE:\(unknown)"),
                                 NSError(domain: "test", code: 2, userInfo: [NSLocalizedDescriptionKey: unknown])] {
                let alert = model.deviceErrorAlert(error, on: target, action: .eject)
                XCTAssertEqual(alert.title, L10n.t("messages.ejectError"))
                XCTAssertEqual(alert.message, L10n.t("errors.checkDisk"))
                XCTAssertTrue(alert.hints.isEmpty)
            }
            let busy = model.deviceErrorAlert(AppError.failed("Resource busy: \(unknown)"), on: target, action: .unmount)
            XCTAssertEqual(busy.message, L10n.t("errors.busy"))
            XCTAssertEqual(busy.hints, [.closeApps])
            let denied = model.deviceErrorAlert(AppError.failed("umount: Operation not permitted"), on: target)
            XCTAssertEqual(denied.message, L10n.t("errors.denied"))
            XCTAssertEqual(denied.hints, [.closeApps, .permissions])
            let label = model.deviceErrorAlert(AppError.coded("RENAME_LABEL_FAILED:\(unknown)"), on: target, action: .rename)
            XCTAssertEqual(label.message, L10n.t("errors.labelWrite", ["error": L10n.t("errors.checkDisk")]))
            XCTAssertTrue(label.hints.isEmpty)
            let dirty = model.deviceErrorAlert(AppError.coded("RENAME_LABEL_FAILED:Volume is dirty"), on: target, action: .rename)
            XCTAssertEqual(dirty.hints, [.windows])
            XCTAssertTrue(dirty.message.contains(L10n.t("errors.unsafeVolume")))
        }
    }

    func testAlertsLocalizeDeviceStagesAndKeepCompletedWorkVisible() {
        let stages: [(DeviceAction, String, String)] = [
            (.repair, "REPAIR_UNMOUNT_FAILED", "repairUnmountFailed"),
            (.repair, "REPAIR_FILESYSTEM_FAILED", "repairFilesystemFailed"),
            (.repair, "REPAIR_REMOUNT_FAILED", "repairRemountFailed"),
            (.rename, "RENAME_UNMOUNT_FAILED", "renameUnmountFailed"),
            (.rename, "RENAME_REMOUNT_FAILED", "renameRemountFailed"),
            (.format, "FORMAT_ERASE_FAILED", "formatEraseFailed"),
            (.format, "FORMAT_UNMOUNT_FAILED", "formatUnmountFailed"),
            (.format, "FORMAT_MKNTFS_FAILED", "formatMkntfsFailed"),
            (.format, "FORMAT_REMOUNT_FAILED", "formatRemountFailed")
        ]
        for language in AppLanguage.allCases where language != .system {
            withModel(language) { model in
                for (action, code, key) in stages {
                    let error = AppError.coded("\(code):Resource busy: /private/path")
                    let alert = model.deviceErrorAlert(error, on: device(), action: action)
                    let titleAction: DeviceAction = code.hasSuffix("_REMOUNT_FAILED") ? .mount : action
                    XCTAssertEqual(alert.title, L10n.t("messages.\(titleAction.rawValue)Error"))
                    XCTAssertEqual(alert.message, L10n.t("messages.\(key)", ["error": L10n.t("errors.busy")]))
                    XCTAssertTrue(alert.message.contains(L10n.t("errors.busy")), "\(language): \(key)")
                    XCTAssertEqual(alert.hints, [.closeApps])
                    XCTAssertFalse(alert.message.contains("/private"))
                }
                for key in ["launchTitle", "instanceLock", "extensions", "installer", "passwordPending", "tool",
                            "ntfs3gMissing", "fsKitVersion", "compatibility", "volumeChanged", "formatIdentity",
                            "readOnly", "checkDisk", "denied", "busy", "unsafeVolume", "labelWrite"] {
                    let text = L10n.t("errors.\(key)", ["error": "test"])
                    XCTAssertFalse(text.isEmpty || text == "errors.\(key)" || text.contains("{"), "\(language): \(key)")
                }
            }
        }
    }

    func testAlertCardBoundsLongMessagesAndDismissesOnlyCurrentAlert() {
        _ = NSApplication.shared
        withModel(.de) { model in
            let short = AppAlert(title: "Nigate", message: "Test", kind: .info)
            let long = AppAlert(title: "Nigate", message: String(repeating: "Test message.\n", count: 100), kind: .error)
            model.alert = short
            model.alert = long
            model.dismissAlert(short.id)
            XCTAssertEqual(model.alert, long)
            for width in [CGFloat(480), TrayLayout.width] {
                @MainActor
                func height(_ alert: AppAlert) -> CGFloat {
                    let card = AppAlertCard(alert: alert).padding(24).frame(width: width).environmentObject(model)
                    return NSHostingView(rootView: card).fittingSize.height
                }
                let shortHeight = height(short)
                XCTAssertLessThan(shortHeight, 250)
                let longHeight = height(long)
                XCTAssertGreaterThan(longHeight, shortHeight)
                XCTAssertLessThan(longHeight, WindowLayout.minHeight)
            }
            model.dismissAlert(long.id)
            XCTAssertFalse(model.hasPresentedDialog)
        }
    }

    func testCancellationHintsRequireBothSwitchesAndPreserveExistingToast() {
        withModel(settings: AppSettings(language: .en)) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            let target = device(uuid: "rename-volume")
            let notice = DeviceNotice(.rename, on: target, devices: [target])
            model.renameDevice = target
            model.cancelRename()
            XCTAssertNil(model.renameDevice)
            XCTAssertNil(model.toast)
            XCTAssertTrue(received.isEmpty)

            model.showToast("existing")
            model.showCancelledAction(notice)
            XCTAssertTrue(received.isEmpty)
            XCTAssertEqual(model.toast, AppToast(text: "existing"))

            model.settings.dynamicIslandHints = false
            model.settings.dynamicIslandCancellationHints = true
            model.showCancelledAction(notice)
            XCTAssertTrue(received.isEmpty)
            XCTAssertEqual(model.toast, AppToast(text: "existing"))

            model.settings.dynamicIslandHints = true
            model.showCancelledAction(notice)
            XCTAssertEqual(received, [expected("“Rename” cancelled · Example", .rename, ["rename-volume"])])
            XCTAssertEqual(model.toast, AppToast(text: "existing"))
        }
    }

    func testFullyCancelledBatchRequiresBothSwitchesAndPreservesExistingToast() {
        withModel(settings: AppSettings(language: .en)) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            let batch = mountBatch
            model.publishBatchResult(batch.summary(succeeded: 0, cancelled: 2))
            XCTAssertTrue(received.isEmpty)

            model.showToast("existing")
            model.publishBatchResult(batch.summary(succeeded: 0, cancelled: 2))
            XCTAssertTrue(received.isEmpty)
            XCTAssertEqual(model.toast, AppToast(text: "existing"))

            model.settings.dynamicIslandHints = false
            model.settings.dynamicIslandCancellationHints = true
            model.publishBatchResult(batch.summary(succeeded: 0, cancelled: 2))
            model.publishBatchResult(batch.summary(succeeded: 2, cancelled: 0))
            XCTAssertTrue(received.isEmpty)
            XCTAssertEqual(model.toast, AppToast(text: "existing"))

            model.settings.dynamicIslandHints = true
            model.publishBatchResult(batch.summary(succeeded: 0, cancelled: 2))
            XCTAssertEqual(received, [
                expected("“Mount” cancelled\nA, B", .mount, ["volume-a", "volume-b"], isBatch: true)
            ])
            XCTAssertEqual(model.toast, AppToast(text: "existing"))
        }
    }

    func testDefaultHintsKeepPartialFailedAndSuccessfulBatchResults() {
        withModel(settings: AppSettings(language: .en)) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            let batch = mountBatch
            model.publishBatchResult(batch.summary(succeeded: 1, cancelled: 1))
            model.publishBatchResult(batch.summary(succeeded: 0, cancelled: 1))
            model.publishBatchResult(batch.summary(succeeded: 2, cancelled: 0))
            model.publishBatchResult(batch.summary(succeeded: 0, cancelled: 0))
            let ids: Set<String> = ["volume-a", "volume-b"]
            XCTAssertEqual(received, [
                expected("Mount · ⚠︎ 1/2 · Cancelled: 1\nA, B", .mount, ids,
                         phase: .summary(succeeded: 1, cancelled: 1), isBatch: true),
                expected("Mount · ⚠︎ 0/2 · Failed: 1 · Cancelled: 1\nA, B", .mount, ids,
                         phase: .summary(succeeded: 0, cancelled: 1, hasFailure: true), isBatch: true),
                expected("Mount · ✓ 2/2\nA, B", .mount, ids, phase: .summary(succeeded: 2, cancelled: 0), isBatch: true),
                expected("Mount · ⚠︎ 0/2 · Failed: 2\nFailed: A, B", .mount, ids,
                         phase: .summary(succeeded: 0, cancelled: 0, hasFailure: true), isBatch: true, failed: ids)
            ])
            XCTAssertNil(model.toast)
        }
    }

    func testDeviceCancellationUsesButtonNotPromptOrConfirmationTitle() {
        withModel(.zhCN) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            let cases: [(DeviceAction, String)] = [
                (.eject, "推出"), (.repair, "修复"), (.format, "格式化")
            ]
            let target = device(uuid: "example-id")
            for (action, title) in cases {
                model.windowConfirm = WindowConfirm(deviceAction: action, on: target, devices: [target]) {
                    XCTFail("取消不应执行 \(action)")
                }
                XCTAssertEqual(model.operationRing.actions, [action])
                XCTAssertTrue(model.operationRing.isInteractive)
                XCTAssertNil(model.progressHint)
                model.cancelWindowConfirm()
                XCTAssertTrue(model.operationRing.actions.isEmpty)
                XCTAssertNil(model.windowConfirm)
                XCTAssertEqual(received, [expected("已取消「\(title)」 · Example", action, ["example-id"])])
                received.removeAll()
                XCTAssertNil(model.toast)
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
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            var runs = 0
            let target = device()
            let confirm = try XCTUnwrap(WindowConfirm(deviceAction: .format, on: target, devices: [target]) {
                runs += 1
            })
            model.windowConfirm = confirm
            model.acceptWindowConfirm()
            XCTAssertNil(model.windowConfirm)
            XCTAssertEqual(runs, 1)
            XCTAssertTrue(received.isEmpty)
            XCTAssertNil(model.toast)

            model.windowConfirm = confirm
            model.dismissWindowConfirm()
            XCTAssertNil(model.windowConfirm)
            model.cancelWindowConfirm()
            XCTAssertEqual(runs, 1)
            XCTAssertTrue(received.isEmpty)
            XCTAssertNil(model.toast)
        }
    }

    func testBatchCancellationPreservesBothMountButtonTitles() throws {
        // 两个按钮作用于同一批卷，分别用新 model，避免第二次取消被正常去重。
        for (key, title) in [("devices.mountAllDevices", "Mount All"), ("devices.mountAll", "Make All Writable")] {
            try withModel(.en) { model in
                var received: [DeviceNotice.Result] = []
                let subscription = model.deviceResults.sink { received.append($0) }
                defer { subscription.cancel() }
                let targets = [device(uuid: "first"), device("disk902s1", uuid: "second", mounted: false)]
                let batch = try XCTUnwrap(DeviceBatch(.mount, devices: targets))
                XCTAssertTrue(batch.requiresConfirmation(enabled: true))
                model.windowConfirm = WindowConfirm(batch: batch, title: L10n.t(key), symbol: "externaldrive") {
                    XCTFail("取消不应执行批量操作")
                }
                XCTAssertEqual(model.operationRing.actions, [.mount])
                XCTAssertNil(model.progressHint)
                model.cancelWindowConfirm()
                XCTAssertTrue(model.operationRing.actions.isEmpty)
                XCTAssertNil(model.windowConfirm)
                XCTAssertEqual(received, [
                    expected("“\(title)” cancelled\nExample (disk901s1), Example (disk902s1)",
                             .mount, ["first", "second"], isBatch: true)
                ])
                XCTAssertNil(model.toast)
            }
        }
    }

    func testBatchAcceptanceOnlyExecutesCallbackOnce() throws {
        try withModel(.en) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            var runs = 0
            let batch = try XCTUnwrap(DeviceBatch(.eject, devices: [device(), device("disk902s1")]))
            model.windowConfirm = WindowConfirm(batch: batch, title: L10n.t("devices.ejectAll"), symbol: "eject") {
                runs += 1
            }
            model.acceptWindowConfirm()
            model.acceptWindowConfirm()
            XCTAssertNil(model.windowConfirm)
            XCTAssertEqual(runs, 1)
            XCTAssertTrue(received.isEmpty)
            XCTAssertNil(model.toast)
        }
    }

    func testOnlyExplicitRenameCancellationPublishesResult() {
        withModel(.en) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            model.renameDevice = device()
            XCTAssertEqual(model.operationRing.actions, [.rename])
            XCTAssertNil(model.progressHint)
            model.renameDevice = nil
            XCTAssertTrue(model.operationRing.actions.isEmpty)
            model.cancelRename()
            XCTAssertTrue(received.isEmpty)
            XCTAssertNil(model.toast)

            model.renameDevice = device()
            model.cancelRename()
            XCTAssertTrue(model.operationRing.actions.isEmpty)
            XCTAssertNil(model.renameDevice)
            XCTAssertEqual(received, [expected("“Rename” cancelled · Example", .rename, ["disk901s1"])])
            XCTAssertNil(model.toast)
        }
    }

    func testSameNameAndReusedDiskNumberDoNotMergeDifferentVolumes() {
        withModel(.en) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            for target in [device(uuid: "first"), device(uuid: "second")] {
                model.devices = [target]
                model.renameDevice = target
                model.cancelRename()
                model.windowConfirm = WindowConfirm(deviceAction: .format, on: target, devices: model.devices) {
                    XCTFail("取消不应执行格式化")
                }
                model.cancelWindowConfirm()
            }
            XCTAssertEqual(received, [
                expected("“Rename” cancelled · Example", .rename, ["first"]),
                expected("“Format” cancelled · Example", .format, ["first"]),
                expected("“Rename” cancelled · Example", .rename, ["second"]),
                expected("“Format” cancelled · Example", .format, ["second"])
            ])
        }
    }

    func testSimultaneousDuplicateNamesIncludeDiskNumbersAndKeepOriginalIdentities() {
        withModel(.en) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            let targets = [device(uuid: "first"), device("disk902s1", uuid: "second")]
            for target in targets {
                model.devices = targets
                model.renameDevice = target
                model.cancelRename()
                model.windowConfirm = WindowConfirm(deviceAction: .format, on: target, devices: targets) {
                    XCTFail("取消不应执行格式化")
                }
                // 确认期间另一个同名卷消失，不改变弹窗记录的目标。
                model.devices = [target]
                model.cancelWindowConfirm()
            }
            XCTAssertEqual(received, [
                expected("“Rename” cancelled · Example (disk901s1)", .rename, ["first"]),
                expected("“Format” cancelled · Example (disk901s1)", .format, ["first"]),
                expected("“Rename” cancelled · Example (disk902s1)", .rename, ["second"]),
                expected("“Format” cancelled · Example (disk902s1)", .format, ["second"])
            ])
        }
    }

    func testSettingsConfirmationDoesNotOptIn() {
        withModel(.en) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            model.toast = AppToast(text: "existing")
            model.windowConfirm = WindowConfirm(
                title: L10n.t("settings.commandLineTool.title"), message: "", symbol: "terminal",
                critical: false, confirmTitle: L10n.t("dialog.confirm"), action: { XCTFail("不应执行设置操作") }
            )
            XCTAssertTrue(model.operationRing.actions.isEmpty)
            model.cancelWindowConfirm()
            XCTAssertNil(model.windowConfirm)
            XCTAssertTrue(received.isEmpty)
            XCTAssertEqual(model.toast, AppToast(text: "existing"))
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
            let sheet = PasswordSheetState(title: "Mock", remember: false, retention: .session)
            let presented = expectation(description: "等待输入 \(action)")
            let cancelled = expectation(description: "取消 \(action)")
            let start: @MainActor () -> Void = {
                model.startDeviceAction(action, confirmed: action == .format, targets: [target]) { owner in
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
            XCTAssertTrue(model.deviceReservations.isEmpty)
            XCTAssertTrue(model.canStart(.eject, on: target))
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

    func testMissingVolumeNameFallsBackToDiskWithoutChangingIdentity() {
        withModel(.en) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            let unnamed = device(name: "", uuid: "unnamed")
            let blank = device("disk902s1", name: "  ")
            model.devices = [unnamed, blank]
            model.renameDevice = unnamed
            model.cancelRename()
            model.windowConfirm = WindowConfirm(deviceAction: .format, on: blank, devices: model.devices) {
                XCTFail("取消不应执行格式化")
            }
            model.cancelWindowConfirm()
            XCTAssertEqual(received, [
                expected("“Rename” cancelled · disk901s1", .rename, ["unnamed"]),
                expected("“Format” cancelled · disk902s1", .format, ["disk902s1"])
            ])
        }
    }

    func testRepeatedRenameCancellationDoesNotSuppressSuccess() {
        withModel(.en) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            let target = device(uuid: "rename-id")
            for _ in 0..<2 {
                model.renameDevice = target
                model.cancelRename()
            }
            XCTAssertEqual(received, [expected("“Rename” cancelled · Example", .rename, ["rename-id"])])

            let notice = DeviceNotice(.rename, on: target, devices: [target])
            let message = DeviceActionSuccess(key: "messages.renameSuccess", params: ["newName": "Archive"])
            model.publishDeviceResult(notice.success(message, on: target, renamedTo: "Archive"))
            XCTAssertEqual(received, [
                expected("“Rename” cancelled · Example", .rename, ["rename-id"]),
                expected("Example was renamed to Archive and remounted", .rename, ["rename-id"],
                         phase: .success(renamedTo: "Archive"))
            ])
            XCTAssertNil(model.toast)
        }
    }

    func testFormatSuccessDisambiguatesSameNamedVolumesAfterCancellation() {
        withModel(.en) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            let targets = [device(uuid: "first"), device("disk902s1", uuid: "second")]
            let message = DeviceActionSuccess(key: "messages.formatSuccess", params: ["name": "Example"])
            for target in targets {
                let notice = DeviceNotice(.format, on: target, devices: targets)
                model.showCancelledAction(notice)
                model.showCancelledAction(notice)
                model.publishDeviceResult(notice.success(message, on: target))
            }
            XCTAssertEqual(received, [
                expected("“Format” cancelled · Example (disk901s1)", .format, ["first"]),
                expected("Example (disk901s1) was formatted as GPT NTFS and remounted", .format, ["first"],
                         phase: .success(renamedTo: nil)),
                expected("“Format” cancelled · Example (disk902s1)", .format, ["second"]),
                expected("Example (disk902s1) was formatted as GPT NTFS and remounted", .format, ["second"],
                         phase: .success(renamedTo: nil))
            ])
        }
    }

    func testFormatSuccessShowsWrittenLabelWithOriginalDiskGrouping() {
        withModel(.zhCN) { _ in
            let target = device("disk4s2", name: "Backup:1")
            let message = DeviceActionSuccess(key: "messages.formatSuccess", params: ["name": "Backup 1"])
            let single = DeviceNotice(.format, on: target, devices: [target])
            XCTAssertEqual(single.success(message, on: target).text,
                           L10n.t("messages.formatSuccess", ["name": "Backup 1"]))
            let grouped = DeviceNotice(.format, on: target, devices: [target, device("disk4s3")])
            XCTAssertEqual(grouped.success(message, on: target).text,
                           L10n.t("messages.formatSuccess", ["name": "disk4 › Backup 1"]))
        }
    }

    func testBatchDeduplicationIgnoresOrderButDistinguishesIdentities() {
        withModel(.en) { model in
            var received: [DeviceNotice.Result] = []
            let subscription = model.deviceResults.sink { received.append($0) }
            defer { subscription.cancel() }
            let a = device(name: "A", uuid: "first")
            let b = device("disk902s1", name: "B", uuid: "second")
            let replacement = device("disk902s1", name: "B", uuid: "third")
            // 反序后文案变化但范围不变；换卷后文案相同但范围变化。
            for targets in [[a, b], [b, a], [a, replacement]] {
                let batch = DeviceNotice(batch: .mount, title: "Mount", targets: targets)
                model.publishBatchResult(batch.summary(succeeded: 0, cancelled: 2))
                model.publishBatchResult(batch.summary(succeeded: 2, cancelled: 0))
            }
            XCTAssertEqual(received, [
                expected("“Mount” cancelled\nA, B", .mount, ["first", "second"], isBatch: true),
                expected("Mount · ✓ 2/2\nA, B", .mount, ["first", "second"],
                         phase: .summary(succeeded: 2, cancelled: 0), isBatch: true),
                expected("“Mount” cancelled\nA, B", .mount, ["first", "third"], isBatch: true),
                expected("Mount · ✓ 2/2\nA, B", .mount, ["first", "third"],
                         phase: .summary(succeeded: 2, cancelled: 0), isBatch: true)
            ])
        }
    }

    func testEveryLanguageSubstitutesLocalizedActionIncludingBothMountStates() {
        let mounted = device()
        // 两种挂载状态用不同的卷，避免相同动作和身份被去重。
        let actions: [(DeviceAction, NTFSDevice, String)] = [
            (.mount, device("disk902s1", mounted: false), "devices.mountDevice"), (.mount, mounted, "devices.mount"),
            (.restore, mounted, "devices.restoreReadOnly"), (.unmount, mounted, "devices.unmount"),
            (.eject, mounted, "devices.eject"), (.repair, mounted, "devices.repair"),
            (.rename, mounted, "devices.rename"), (.format, mounted, "devices.format")
        ]
        for language in AppLanguage.allCases where language != .system {
            withModel(language) { model in
                var received: [DeviceNotice.Result] = []
                let subscription = model.deviceResults.sink { received.append($0) }
                defer { subscription.cancel() }
                XCTAssertNotNil(L10n.resource("Locales/\(language.rawValue).json"))
                let template = L10n.t("messages.cancelled")
                XCTAssertTrue(template.contains("{action}"), language.rawValue)
                for (action, target, key) in actions {
                    let title = L10n.t(key)
                    let context = "\(language.rawValue): \(key)"
                    XCTAssertNotEqual(title, key, context)
                    XCTAssertFalse(title.isEmpty, context)
                    XCTAssertEqual(action.localizedTitle(for: target), title, context)
                    model.showCancelledAction(DeviceNotice(action, on: target, devices: [target]))
                    let message = template.replacingOccurrences(of: "{action}", with: title)
                    XCTAssertEqual(received, [expected(message + " · Example", action, [target.disk])], context)
                    XCTAssertFalse(received.first?.text.contains("{action}") ?? true, context)
                    received.removeAll()
                }
                XCTAssertNil(model.toast)
            }
        }
    }
}
