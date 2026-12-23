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
        if switched || (previous.savePassword && !settings.savePassword) {
            AdminPassword.forget()
        }
        if switched || (previous.keepAuthorization && !settings.keepAuthorization) {
            mountAuthorization.revoke()
        }

        // 标题和底部提示是翻译结果，不是 key。换表后必须重算。
        if previous.language != settings.language {
            L10n.apply(settings.language)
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

    /// 可用性只限制新选择，不改写已保存的 FSKit 偏好。
    func selectMountBackend(_ backend: NigateMountBackend) {
        guard backend != settings.mountBackend else { return }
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
                title: L10n.t("dialog.error"),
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
            alert = AppAlert(title: L10n.t("dialog.error"), message: L10n.t("dependencies.autoInstallFailed", ["error": error.localizedDescription]), kind: .error)
        }
    }

    func checkUpdates() async {
        guard !isCheckingUpdates else { return }
        isCheckingUpdates = true
        defer { isCheckingUpdates = false }

        updateCheckNotices.send(L10n.t("about.checkingUpdates"))
        guard let url = URL(string: "https://api.github.com/repos/hoochanlon/Free-NTFS-for-Mac/releases/latest") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let tag = (json?["tag_name"] as? String)?.trimmingCharacters(in: CharacterSet(charactersIn: "v")) ?? ""
            if tag.isEmpty {
                updateCheckNotices.send(L10n.t("about.invalidRelease"))
            } else if tag == appVersion {
                updateCheckNotices.send(L10n.t("about.upToDate", ["version": appVersion]))
            } else {
                updateCheckNotices.send(L10n.t("about.updateAvailable", ["version": tag]))
                if let page = URL(string: githubReleases) { NSWorkspace.shared.open(page) }
            }
        } catch {
            updateCheckNotices.send(L10n.t("about.checkFailed"))
        }
    }
}
