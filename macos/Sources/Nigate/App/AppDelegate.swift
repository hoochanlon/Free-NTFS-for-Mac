import AppKit
import Darwin
import SwiftUI

extension Notification.Name {
    static let nigateReveal = Notification.Name("io.hoochanlon.github.reveal")
}

enum CommandLineRoute {
    static func tab(for url: URL) -> AppTab? {
        // 只接受两个完整地址，不能忽略尾部斜杠、空查询串等附加内容。
        switch url.absoluteString {
        case "nigate://devices": return .devices
        case "nigate://settings": return .settings
        default: return nil
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var model: AppModel? {
        didSet { applyPendingRoute() }
    }
    private var pendingTab = SwiftPMCommand.current?.tab
    let menuLocalization = MainMenuLocalization()

    func application(_ application: NSApplication, open urls: [URL]) {
        // 冷启动时 URL 可能先于场景绑定到达，只保留最后一个有效目标。
        guard let tab = urls.compactMap(CommandLineRoute.tab(for:)).last else { return }
        pendingTab = tab
        applyPendingRoute()
    }

    private func applyPendingRoute() {
        guard let model, let tab = pendingTab else { return }
        pendingTab = nil
        TrayController.shared.dismiss()
        withTransaction(\.disablesAnimations, true) { model.setTab(tab) }
        model.revealMainWindow()
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        // 第二次双击不能再留一个无窗口进程。锁失败就唤醒已有实例然后立刻结束。
        let acquired: Bool
        do {
            acquired = try InstanceLock.acquire()
        } catch {
            // 不能把锁文件错误当成已独占，也不能误报成另一实例正在运行。
            // 此时可能还没有 SwiftUI 窗口或已初始化的语言表。
            L10n.apply(SettingsStore.load().language)
            let alert = NSAlert()
            alert.alertStyle = .critical
            alert.messageText = L10n.t("errors.launchTitle")
            alert.informativeText = L10n.t("errors.instanceLock")
            alert.addButton(withTitle: L10n.t("dialog.ok"))
            alert.runModal()
            Darwin._exit(1)
        }
        guard acquired else {
            // 临时配置也共用设备操作锁，不能把已运行的日常实例当作全新实例唤醒。
            if NigateProfile.current.isFresh {
                let message = "Nigate is already running. Quit it completely (⌘Q) before using --fresh.\n"
                FileHandle.standardError.write(Data(message.utf8))
                Darwin._exit(1)
            }
            let bundleID = Bundle.main.bundleIdentifier ?? "io.hoochanlon.github"
            NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .first { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }?
                .activate(options: [.activateAllWindows])
            DistributedNotificationCenter.default().postNotificationName(
                .nigateReveal,
                object: SwiftPMCommand.current?.tab?.rawValue,
                userInfo: nil,
                deliverImmediately: true
            )
            Darwin._exit(0)
        }
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(revealFromSecondLaunch(_:)),
            name: .nigateReveal,
            object: nil
        )
        // 锁屏和快速用户切换时仅取消待验证请求，保留已记住的密码。
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(sessionDidLock(_:)),
            name: Notification.Name("com.apple.screenIsLocked"), object: nil,
            suspensionBehavior: .deliverImmediately
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(sessionDidLock(_:)),
            name: NSWorkspace.sessionDidResignActiveNotification, object: nil
        )
        // 保持 Info.plist 的菜单栏代理。窗口还没出现就升成 regular，
        // 慢启动时 Dock 会先写出「正在后台运行」，退出也摘不掉。
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(mainWindowWillClose(_:)),
            name: NSWindow.willCloseNotification,
            object: nil
        )
        // Dock / Finder 走 Info.plist 的 CFBundleIconFile。
        // 运行时改 applicationIconImage 会跳过系统对 App 图标的遮罩和网格留白，
        // Dock 里会显得比 Chrome / VS Code 更大，也和 Finder 里的 .app 图标对不上。
        menuLocalization.refresh()
        editingMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            Self.handleEditingShortcut(event) ? nil : event
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard let model, model.settings.authorizationMode == .system || model.tab == .settings else { return }
        Task { await model.mountAuthorization.refresh() }
    }

    func applicationWillUpdate(_ notification: Notification) {
        menuLocalization.refreshIfNeeded()
    }

    // 不保留隐藏菜单。只有文本编辑器获得焦点时才接管原来由「编辑」分发的快捷键。
    private var editingMonitor: Any?

    private static func handleEditingShortcut(_ event: NSEvent) -> Bool {
        guard let editor = event.window?.firstResponder as? NSTextView,
              let key = event.charactersIgnoringModifiers?.lowercased() else { return false }
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let action: Selector
        switch (modifiers, key) {
        case (.command, "a"): action = #selector(NSText.selectAll(_:))
        case (.command, "c"): action = #selector(NSText.copy(_:))
        case (.command, "x"): action = #selector(NSText.cut(_:))
        case (.command, "v"): action = #selector(NSText.paste(_:))
        case ([.command, .option, .shift], "v"): action = #selector(NSTextView.pasteAsPlainText(_:))
        case (.command, "z"):
            guard let manager = editor.undoManager, manager.canUndo else { return false }
            manager.undo()
            return true
        case ([.command, .shift], "z"):
            guard let manager = editor.undoManager, manager.canRedo else { return false }
            manager.redo()
            return true
        default: return false
        }
        return NSApp.sendAction(action, to: editor, from: nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // 退出过程中如果还返回 false，进程会以无窗口的 regular 应用留在 Dock，文案就是「正在后台运行」。
        guard let model else {
            Darwin._exit(0)
        }
        if model.quitPhase == .exiting {
            model.quitImmediately()
            Darwin._exit(0)
        }
        if model.quitPhase == .confirming {
            // 确认画在主窗口。关主窗口就是丢失宿主。
            model.quitImmediately()
            Darwin._exit(0)
        }
        model.withdrawToTray()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // 不能取消。取消一次后，系统后续退出不再回调，Dock 只剩「正在后台运行」。
        if let model {
            model.quitImmediately()
        }
        Darwin._exit(0)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        // 托盘面板可见不代表主窗口可见。主窗口已显示时仍由系统处理。
        guard let model, !model.isMainWindowVisible else { return true }
        TrayController.shared.dismiss()
        model.revealMainWindow()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.shutdown()
    }

    @objc private func mainWindowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        let isMain = window.title == "Nigate" || window.identifier?.rawValue == "main"
        guard isMain else { return }
        guard let model else { return }
        if model.quitPhase == .confirming {
            let closing = window
            DispatchQueue.main.async {
                let stillVisible = NSApp.windows.contains {
                    $0 !== closing && $0.isVisible && ($0.title == "Nigate" || $0.identifier?.rawValue == "main")
                }
                if stillVisible { return }
                model.quitImmediately()
            }
            return
        }
        if model.quitPhase != .idle {
            let closing = window
            DispatchQueue.main.async {
                let stillVisible = NSApp.windows.contains {
                    $0 !== closing && $0.isVisible && ($0.title == "Nigate" || $0.identifier?.rawValue == "main")
                }
                if !stillVisible {
                    model.quitImmediately()
                }
            }
            return
        }
        guard !model.suppressesTrayWithdraw else { return }
        let mainStillVisible = NSApp.windows.contains {
            $0 !== window && $0.isVisible && ($0.title == "Nigate" || $0.identifier?.rawValue == "main")
        }
        if !mainStillVisible {
            model.withdrawToTray()
        }
    }

    @objc private func sessionDidLock(_ notification: Notification) {
        model?.sessionDidLock()
    }

    @objc private func revealFromSecondLaunch(_ notification: Notification) {
        // SwiftPM 不走 Launch Services。只转交页面，不执行来自通知的命令。
        guard NigateBuildConfig.isSwiftPM, let target = notification.object as? String,
              let tab = AppTab(rawValue: target), tab == .devices || tab == .settings else {
            model?.revealMainWindow()
            return
        }
        pendingTab = tab
        applyPendingRoute()
    }
}

/// 同一用户只能留一个 Nigate。文件锁随进程结束释放，不依赖窗口或 Dock 状态。
@MainActor
enum InstanceLock {
    private static var fd: Int32 = -1

    static func acquire() throws -> Bool {
        if fd >= 0 { return true }
        let root = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        let directory = root.appendingPathComponent("Nigate", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let opened = try openLock(at: directory.appendingPathComponent("instance.lock")) else { return false }
        fd = opened
        return true
    }

    /// 只有已有实例持锁才返回 nil。子进程（包括驻留的挂载服务）不继承此锁。
    static func openLock(at url: URL) throws -> Int32? {
        let opened = open(url.path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, S_IRUSR | S_IWUSR)
        guard opened >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        while flock(opened, LOCK_EX | LOCK_NB) != 0 {
            let code = errno
            if code == EINTR { continue }
            close(opened)
            if code == EWOULDBLOCK { return nil }
            throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
        }
        return opened
    }
}
