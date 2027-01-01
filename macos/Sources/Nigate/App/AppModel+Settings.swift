import AppKit
import Foundation
import NigateFSKitCore
import ServiceManagement

extension AppModel {
    func persist() {
        let previous = lastPersistedSettings
        saveSettings(settings)
        lastPersistedSettings = settings
        let switched = previous.authorizationMode != settings.authorizationMode
        if switched || previous.passwordRetention != settings.passwordRetention ||
            (previous.rememberPassword && !settings.rememberPassword) {
            PasswordMemory.forget()
        }
        if switched { updateStatus() }
        if switched || (previous.keepAuthorization && !settings.keepAuthorization) {
            mountAuthorization.revoke()
        }

        // 标题和底部提示是翻译结果，不是 key。换表后必须重算。
        if previous.language != settings.language {
            let previousLanguage = L10n.language
            L10n.apply(settings.language)
            if previousLanguage != L10n.language { guideReading.languageChanged() }
            updateStatus()
            publishBottomProgress()
            languageStamp += 1
            TrayController.shared.reload()
        }
        if previous.themeIsLight != settings.themeIsLight {
            applyAppearance()
        }
        // 注册登录项可能同步阻塞主线程，只在开关变化时调用。
        if previous.autoStart != settings.autoStart {
            applyLoginItem()
        }
        if previous.sleepMode != settings.sleepMode {
            sleepGuard.setMode(settings.sleepMode, disks: mountedWholeDisks())
        }
        if previous.trayActivityPulse != settings.trayActivityPulse ||
            previous.trayOperationRing != settings.trayOperationRing {
            TrayController.shared.reload()
        }
    }

    /// 两个版本共用设置。精简版只回退显示，不在保存其他设置时覆盖原来的指南偏好。
    var startupTab: AppTab {
        get { settings.startupTab == .help && !hasGuide ? .dependencies : settings.startupTab }
        set {
            guard newValue != .help || hasGuide else { return }
            settings.startupTab = newValue
            persist()
        }
    }

    /// 关窗不会销毁 AppModel，上次停留的标签页与冷启动偏好互相独立。
    var trayMainWindowTab: AppTab {
        switch settings.trayMainWindowBehavior {
        case .openDevices: .devices
        case .rememberLastTab: tab
        }
    }

    var sleepMode: SleepMode {
        get { settings.sleepMode }
        set {
            guard !protectLocked, newValue != settings.sleepMode else { return }
            settings.applySleepMode(newValue)
            persist()
        }
    }

    func cycleSleep() {
        switch sleepMode {
        case .off: sleepMode = .always
        case .always: sleepMode = .smart
        case .smart: sleepMode = .off
        }
    }

    var restoreStatusLock: Bool {
        get { settings.restoreStatusLock }
        set {
            guard !newValue || protectLocked, newValue != settings.restoreStatusLock else { return }
            settings.restoreStatusLock = newValue
            persist()
        }
    }

    func toggleProtect() {
        protectLocked.toggle()
        showToast(protectLocked ? L10n.t("app.protectLocked") : L10n.t("app.protectUnlocked"))
    }

    func toggleTheme() {
        settings.themeIsLight.toggle()
        persist()
    }

    var canChangeAuthorization: Bool {
        quitPhase == .idle && busyDisks.isEmpty && deviceReservations.isEmpty &&
            passwordSheet == nil && !passwordValidationInProgress && !passwordStorageBusy
    }

    func selectAuthorization(_ mode: MountAuthorizationMode) {
        guard canChangeAuthorization, settings.authorizationMode != mode else { return }
        if mode == .password {
            settings.authorizationMode = .password
            persist()
            return
        }
        guard mountAuthorization.status != .unavailable else { return }
        guard settings.mountBackend == .ntfs3gCompatibility else {
            alert = AppAlert(title: L10n.t("settings.authorization.title"),
                             message: L10n.t("settings.authorization.unsupported"), kind: .error)
            return
        }
        let ready = mountAuthorization.status == .enabled
        presentWindowConfirm(
            title: L10n.t("settings.authorization.enableTitle"),
            message: L10n.t(ready ? "settings.authorization.systemNote" : "settings.authorization.enableNote"),
            symbol: "lock.shield", confirmTitle: L10n.t("dialog.confirm")
        ) { [weak self] in
            // 审批期间保持原模式。只有用户明确选择且系统已经批准才提交偏好。
            self?.manageMountHelper(install: true, switchMode: true, requireEnabled: ready)
        }
    }

    func manageMountHelper(install: Bool, switchMode: Bool = false, requireEnabled: Bool = false) {
        guard canChangeAuthorization, install || settings.authorizationMode == .password else { return }
        do {
            try mountAuthorization.updateRegistration(install: install, requireEnabled: requireEnabled)
            if install, switchMode, mountAuthorization.status == .enabled, settings.mountBackend == .ntfs3gCompatibility {
                if settings.passwordRetention == .permanent {
                    Task {
                        do {
                            try await forgetPassword()
                            guard canChangeAuthorization, mountAuthorization.status == .enabled else { return }
                            settings.authorizationMode = .system
                            persist()
                        } catch { reportPasswordStorageError(error) }
                    }
                } else {
                    settings.authorizationMode = .system
                    persist()
                }
            }
        } catch {
            alert = AppAlert(title: L10n.t("settings.authorization.helper"),
                             message: L10n.systemAuthorizationUnavailable, kind: .error)
        }
    }

    /// 可用性只限制新选择，不改写已保存的 FSKit 偏好。
    func selectMountBackend(_ backend: NigateMountBackend) {
        guard canChangeAuthorization, backend != settings.mountBackend else { return }
        guard settings.authorizationMode != .system || backend != .fsKit else { return }
        guard backend != .fsKit || MountBackendPolicy.canUseFSKit() else { return }
        settings.mountBackend = backend
        persist()
    }

    func applyAppearance() {
        NSApp.appearance = NSAppearance(named: settings.themeIsLight ? .aqua : .darkAqua)
        TrayController.shared.reload()
    }

    func scheduleLoginItemRegistration() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard quitPhase != .exiting else { return }
            applyLoginItem()
        }
    }

    private func applyLoginItem() {
        // 临时配置的默认关闭和测试中的切换都不能修改系统登录项。
        guard !NigateProfile.current.isFresh else { return }
        if #available(macOS 13.0, *) {
            do {
                if settings.autoStart {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {}
        }
    }

    // MARK: - 依赖安装与更新

    func openTerminalApp() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal"),
              NSWorkspace.shared.open(url) else {
            alert = AppAlert(
                title: L10n.t("dependencies.title"),
                message: L10n.t("dependencies.openTerminalFailed"),
                kind: .error
            )
            return
        }
    }

    func openInstaller() {
        do {
            try Installer.openTerminal(language: settings.language)
            showToast(L10n.t("dependencies.autoInstallOpened"))
        } catch {
            alert = AppAlert(title: L10n.t("dependencies.autoInstall"),
                             message: L10n.t("errors.installer"), kind: .error)
        }
    }

    func checkUpdates() async {
        // 先收起“关于”，即使已有检查或下载在进行，也不要让 sheet 挡住主窗口的提示。
        let fromAbout = aboutOpen
        if fromAbout { aboutOpen = false }
        guard !isCheckingUpdates else { return }
        let inApp = NigateBuildConfig.downloadsUpdates
        if inApp {
            if !fromAbout { revealMainWindow() }
            // 仅复用进行中的任务。手动检查需要重新确认发布版本和本地文件。
            if updates.busy {
                updates.isPanelPresented = true
                return
            }
            updates.isPanelPresented = false
        }
        isCheckingUpdates = true
        defer { isCheckingUpdates = false }
        if !inApp { updateCheckNotices.send(.init(text: L10n.t("about.checkingUpdates"))) }
        let notice = await updates.check(lite: NigateBuildConfig.usesLitePackage(hasGuide: hasGuide))
        let hasUpdate = updates.release?.comparison == .orderedAscending
        // 可操作的结果只显示面板；关闭灵动岛时也要让用户看到检查结果。
        if inApp && (hasUpdate || notice.isError || !settings.dynamicIslandHints) {
            updates.isPanelPresented = true
            return
        }
        updateCheckNotices.send(notice)
        if !inApp, hasUpdate, let page = URL(string: githubReleases) {
            NSWorkspace.shared.open(page)
        }
    }
}
