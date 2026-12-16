import AppKit
import Darwin
import Foundation

enum DockPresence {
    enum Action: Equatable {
        case show, hide, exit, leave
    }

    /// 杀进程前先让 Dock 摘图标；窗口仍在时直接降级会留下后台图标。
    enum ExitPrep: Equatable {
        case hideWindowsThenDrop, drop, none
    }

    static func action(phase: AppQuitPhase, windowVisible: Bool, policyIsRegular: Bool) -> Action {
        switch phase {
        case .exiting:
            return .leave
        case .confirming, .idle:
            if windowVisible { return policyIsRegular ? .leave : .show }
            return policyIsRegular ? .hide : .leave
        }
    }

    static func exitPrep(windowVisible: Bool, policyIsRegular: Bool) -> ExitPrep {
        if windowVisible { return .hideWindowsThenDrop }
        if policyIsRegular { return .drop }
        return .none
    }
}

/// 标题栏、托盘、Cmd+Q 共用：确认之前不能直接退出。
enum QuitRequest: Equatable {
    case exitNow, presentConfirm

    static func decide(phase: AppQuitPhase, didHardExit: Bool) -> QuitRequest {
        if phase == .exiting || didHardExit { return .exitNow }
        return .presentConfirm
    }
}

/// 确认只画在主窗口；窗口未出现或被拆掉时才退出。
enum QuitConfirmWatchdog: Equatable {
    case keep, exit

    static func decide(confirmOpen: Bool, mainWindowVisible: Bool) -> QuitConfirmWatchdog {
        if confirmOpen && mainWindowVisible { return .keep }
        return .exit
    }
}

/// 仅供窗口生命周期使用的内部状态，避免开放设备及扫描状态。
@MainActor
final class AppWindowLifecycleState {
    var withdrawSeq: UInt64 = 0
    var quitWatchSeq: UInt64 = 0
    var didHardExit = false
}

@MainActor
extension AppModel {
    func revealMainWindow() {
        guard quitPhase != .exiting else { return }
        windowLifecycle.withdrawSeq += 1
        let seq = windowLifecycle.withdrawSeq
        if let window = Self.visibleMainWindow() ?? Self.mainWindow() {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            if Self.visibleMainWindow() != nil {
                applyDockPresence()
                return
            }
        } else {
            openMainWindow?()
            NSApp.activate(ignoringOtherApps: true)
        }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.quitPhase != .exiting, self.windowLifecycle.withdrawSeq == seq else { return }
            (Self.visibleMainWindow() ?? Self.mainWindow())?.makeKeyAndOrderFront(nil)
            self.promoteDock(seq, attempt: 0)
        }
    }

    /// 主窗口真正出现之后才升为 regular，避免慢启动留下后台图标。
    func noteMainWindowOnScreen() {
        guard quitPhase != .exiting else { return }
        promoteDock(windowLifecycle.withdrawSeq, attempt: 0)
    }

    func bindOpenMainWindow(_ opener: @escaping @MainActor () -> Void) {
        openMainWindow = opener
    }

    var suppressesTrayWithdraw: Bool { quitPhase != .idle }

    /// 标题栏、托盘、Cmd+Q 都走这里，确认之前不调用 terminate。
    func requestQuit() {
        switch QuitRequest.decide(phase: quitPhase, didHardExit: windowLifecycle.didHardExit) {
        case .exitNow:
            quitImmediately()
        case .presentConfirm:
            presentQuitConfirm()
        }
    }

    func presentQuitConfirm() {
        guard quitPhase != .exiting, !windowLifecycle.didHardExit else { return }
        setQuitPhase(.confirming)
        aboutOpen = false
        supportOpen = false
        cancelPassword()
        renameDevice = nil
        alert = nil
        windowConfirm = nil
        TrayController.shared.dismiss()
        quitConfirmOpen = true
        revealMainWindow()
        windowLifecycle.quitWatchSeq += 1
        let watch = windowLifecycle.quitWatchSeq
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self, self.quitPhase == .confirming, self.windowLifecycle.quitWatchSeq == watch else { return }
            let lost = QuitConfirmWatchdog.decide(
                confirmOpen: self.quitConfirmOpen,
                mainWindowVisible: Self.visibleMainWindow() != nil
            )
            if lost == .exit {
                self.quitImmediately()
            }
        }
    }

    func presentWindowConfirm(
        title: String,
        message: String = "",
        volumeRows: [String] = [],
        prefersWideLayout: Bool = false,
        symbol: String,
        critical: Bool = false,
        confirmTitle: String,
        cancellationActionTitle: String? = nil,
        action: @escaping @MainActor () -> Void
    ) {
        presentWindowConfirm(WindowConfirm(
            title: title,
            message: message,
            volumeRows: volumeRows,
            prefersWideLayout: prefersWideLayout,
            symbol: symbol,
            critical: critical,
            confirmTitle: confirmTitle,
            cancellationActionTitle: cancellationActionTitle,
            action: action
        ))
    }

    func presentWindowConfirm(_ confirm: WindowConfirm) {
        guard quitPhase == .idle else { return }
        aboutOpen = false
        supportOpen = false
        cancelPassword()
        renameDevice = nil
        alert = nil
        TrayController.shared.dismiss()
        revealMainWindow()
        windowConfirm = confirm
    }

    func showCancelledAction(_ title: String) {
        guard settings.dynamicIslandHints, settings.dynamicIslandCancellationHints else { return }
        showToast(L10n.t("messages.cancelled", ["action": title]))
    }

    func cancelRename() {
        guard let device = renameDevice else { return }
        renameDevice = nil
        showCancelledAction(DeviceAction.rename.localizedTitle(for: device))
    }

    func cancelWindowConfirm() {
        let title = windowConfirm?.cancellationActionTitle
        windowConfirm = nil
        if let title { showCancelledAction(title) }
    }

    func acceptWindowConfirm() {
        let action = windowConfirm?.action
        windowConfirm = nil
        action?()
    }

    func dismissWindowConfirm() {
        windowConfirm = nil
    }

    func cancelQuit() {
        guard quitPhase != .exiting else { return }
        let resumeScan = shouldResumeScanAfterQuitCancellation
        quitConfirmOpen = false
        setQuitPhase(.idle)
        guard resumeScan else { return }
        Task { await refreshDevices() }
    }

    func confirmQuit() {
        quitConfirmOpen = false
        quitImmediately()
    }

    /// 不走 NSApp.terminate 或 exit；重入时也必须退出，避免卡在清理。
    func quitImmediately() {
        if windowLifecycle.didHardExit {
            Darwin._exit(0)
        }
        windowLifecycle.didHardExit = true
        setQuitPhase(.exiting)
        quitConfirmOpen = false
        let pid = ProcessInfo.processInfo.processIdentifier
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.2) {
            Darwin.kill(pid, SIGKILL)
        }
        dropDockIcon()
        shutdown()
        if NSApp.modalWindow != nil { NSApp.stopModal() }
        Darwin._exit(0)
    }

    func withdrawToTray() {
        guard quitPhase == .idle else { return }
        windowLifecycle.withdrawSeq += 1
        let seq = windowLifecycle.withdrawSeq
        DispatchQueue.main.async { [weak self] in
            self?.finishWithdraw(seq, attempt: 0)
        }
    }

    /// 窗口离开屏幕后才降级；慢启动时持续重试，避免 Dock 留下后台图标。
    private func finishWithdraw(_ seq: UInt64, attempt: Int) {
        guard quitPhase == .idle, windowLifecycle.withdrawSeq == seq else { return }
        let visible = Self.mainWindows().filter(\.isVisible)
        if !visible.isEmpty {
            if attempt == 20 || attempt >= 40 {
                visible.forEach { $0.orderOut(nil) }
            }
            let delay: TimeInterval = attempt < 40 ? 0.05 : 0.5
            let next = attempt < 40 ? attempt + 1 : attempt
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.finishWithdraw(seq, attempt: next)
            }
            return
        }
        if NSApp.activationPolicy() != .accessory {
            NSApp.setActivationPolicy(.accessory)
        }
        if NSApp.activationPolicy() == .regular, attempt < 60 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.finishWithdraw(seq, attempt: attempt + 1)
            }
        }
    }

    private func promoteDock(_ seq: UInt64, attempt: Int) {
        guard quitPhase != .exiting, windowLifecycle.withdrawSeq == seq else { return }
        if Self.visibleMainWindow() != nil {
            let shouldActivate = NSApp.activationPolicy() != .regular
            applyDockPresence()
            if shouldActivate {
                NSApp.activate(ignoringOtherApps: true)
                Self.visibleMainWindow()?.makeKeyAndOrderFront(nil)
            }
            return
        }
        let delay: TimeInterval = attempt < 30 ? 0.05 : 0.5
        let next = attempt < 30 ? attempt + 1 : attempt
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.promoteDock(seq, attempt: next)
        }
    }

    private func dropDockIcon() {
        let prep = DockPresence.exitPrep(
            windowVisible: Self.visibleMainWindow() != nil,
            policyIsRegular: NSApp.activationPolicy() == .regular
        )
        guard prep != .none else { return }
        let windows = NSApp.windows
        windows.forEach { $0.orderOut(nil) }
        if NSApp.activationPolicy() != .accessory {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    private func applyDockPresence() {
        switch DockPresence.action(
            phase: quitPhase,
            windowVisible: Self.visibleMainWindow() != nil,
            policyIsRegular: NSApp.activationPolicy() == .regular
        ) {
        case .show:
            NSApp.setActivationPolicy(.regular)
        case .hide:
            NSApp.setActivationPolicy(.accessory)
        case .exit:
            quitImmediately()
        case .leave:
            break
        }
    }

    private static func isMainWindow(_ window: NSWindow) -> Bool {
        if window is NSPanel { return false }
        if window.title == "Nigate" || window.identifier?.rawValue == "main" { return true }
        // SwiftUI 写上 title / identifier 之前的一帧也要识别。
        return window.level == .normal && window.frame.width > 200 && window.frame.height > 200
    }

    // 打开托盘会转移键盘焦点，不能用 isKeyWindow 判断主窗口是否仍在显示。
    var isMainWindowVisible: Bool { Self.visibleMainWindow() != nil }

    private static func visibleMainWindow() -> NSWindow? {
        NSApp.windows.first { window in
            isMainWindow(window)
                && window.isVisible
                && !window.isMiniaturized
                && window.frame.width > 200
                && window.frame.height > 200
        }
    }

    private static func mainWindows() -> [NSWindow] {
        NSApp.windows.filter(isMainWindow)
    }

    private static func mainWindow() -> NSWindow? {
        visibleMainWindow() ?? mainWindows().first
    }
}
