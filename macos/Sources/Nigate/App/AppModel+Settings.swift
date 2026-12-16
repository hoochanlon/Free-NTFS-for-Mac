import AppKit
import Foundation
import NigateFSKitCore
import ServiceManagement

extension AppModel {
    func persist() {
        let previous = lastPersistedSettings
        saveSettings(settings)
        lastPersistedSettings = settings
        if previous.savePassword && !settings.savePassword {
            AdminPassword.forget()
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

    func setTab(_ next: AppTab) {
        tab = next
    }

    func cycleSleep() {
        guard !protectLocked else { return }
        let next: SleepMode
        switch settings.sleepMode {
        case .off: next = .always
        case .always: next = .smart
        case .smart: next = .off
        }
        settings.applySleepMode(next)
        // 休眠切换高频：只落盘和更新防休眠策略。
        SettingsStore.save(settings)
        lastPersistedSettings = settings
        sleepGuard.setMode(next, disks: mountedWholeDisks())
    }

    func toggleProtect() {
        protectLocked.toggle()
        showToast(protectLocked ? L10n.t("app.protectLocked") : L10n.t("app.protectUnlocked"))
    }

    func toggleTheme() {
        settings.themeIsLight.toggle()
        persist()
    }

    /// 启动探测和实际挂载都要纠正不可用的 FSKit 选择。
    func resolvedMountBackend() -> NigateMountBackend {
        let resolved = MountBackendPolicy.sanitize(settings.mountBackend)
        if resolved != settings.mountBackend {
            settings.mountBackend = resolved
            persist()
        }
        return resolved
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
        showToast(L10n.t("about.checkingUpdates"))
        guard let url = URL(string: "https://api.github.com/repos/hoochanlon/Free-NTFS-for-Mac/releases/latest") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let tag = (json?["tag_name"] as? String)?.trimmingCharacters(in: CharacterSet(charactersIn: "v")) ?? ""
            if tag.isEmpty {
                showToast(L10n.t("about.invalidRelease"))
            } else if tag == appVersion {
                showToast(L10n.t("about.upToDate", ["version": appVersion]))
            } else {
                showToast(L10n.t("about.updateAvailable", ["version": tag]))
                if let page = URL(string: githubReleases) { NSWorkspace.shared.open(page) }
            }
        } catch {
            showToast(L10n.t("about.checkFailed"))
        }
    }
}
