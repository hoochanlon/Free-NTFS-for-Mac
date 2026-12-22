import AppKit

/// 保留系统窗口命令和服务，只在主菜单结构或应用语言变化时处理菜单栏。
@MainActor
final class MainMenuLocalization: NSObject {
    private weak var appliedBar: NSMenu?
    private weak var visibleHelpMenu: NSMenu?
    // NSApp.helpMenu 设为 nil 时 AppKit 会自行挑选菜单插入搜索框，改用不挂到菜单栏的菜单。
    private let helpSearchMenu = NSMenu()
    private var updating = false

    override init() {
        super.init()
        for name in [NSMenu.didAddItemNotification, NSMenu.didChangeItemNotification, NSMenu.didBeginTrackingNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(menuChanged(_:)), name: name, object: nil)
        }
    }

    // SwiftUI 可能分多步插入菜单。等插入结束，在窗口更新前一次处理，不在插入回调中删除。
    func refreshIfNeeded() {
        // SwiftUI 更新命令时可能重新指定系统帮助菜单，即使菜单栏本身没变。
        if appliedBar !== NSApp.mainMenu || NSApp.helpMenu !== helpSearchMenu { refresh() }
    }

    func refresh() {
        guard !updating, let bar = NSApp.mainMenu else { return }
        updating = true
        defer { updating = false }
        if NSApp.helpMenu !== helpSearchMenu {
            visibleHelpMenu = NSApp.helpMenu
            NSApp.helpMenu = helpSearchMenu
        }
        Self.apply(to: bar, windows: NSApp.windowsMenu, help: visibleHelpMenu, services: NSApp.servicesMenu)
        appliedBar = bar
    }

    @objc private func menuChanged(_ notification: Notification) {
        guard !updating, let menu = notification.object as? NSMenu, let bar = NSApp?.mainMenu else { return }
        if menu === bar {
            if notification.name == NSMenu.didBeginTrackingNotification {
                // 主菜单开始跟踪时，系统可能刚重新校验过「隐藏」等命令。
                updating = true
                defer { updating = false }
                for case let submenu? in [bar.items.first?.submenu, visibleHelpMenu] {
                    Self.localizeCommands(in: submenu, services: NSApp.servicesMenu)
                }
            } else {
                // 插入后才设置标题或关联子菜单时，也要清掉新出现的系统菜单。
                appliedBar = nil
            }
            return
        }

        updating = true
        defer { updating = false }
        if menu === NSApp.servicesMenu ||
            (menu.supermenu?.supermenu === bar && Self.titleKeys[menu.title] == "menu.services") {
            Self.localizeServices(in: menu)
            return
        }
        if menu.supermenu === bar, menu !== NSApp.windowsMenu {
            Self.localizeCommands(in: menu, services: NSApp.servicesMenu)
            return
        }

        // AppKit 会在展开时才填充平铺子菜单，也会根据窗口状态改写单项标题。
        guard let windows = NSApp.windowsMenu else { return }
        var ancestor: NSMenu? = menu
        while let current = ancestor, current !== windows { ancestor = current.supermenu }
        guard ancestor === windows else { return }
        if let index = notification.userInfo?["NSMenuItemIndex"] as? Int,
           menu.items.indices.contains(index), let item = menu.item(at: index) {
            Self.localizeWindowItem(item)
        } else {
            Self.localizeWindowMenu(menu)
        }
    }

    private static let actionKeys = [
        "hide:": "menu.hide",
        "hideOtherApplications:": "menu.hideOthers",
        "unhideAllApplications:": "menu.showAll",
        "performClose:": "menu.close",
        "performMiniaturize:": "menu.minimize",
        "miniaturizeAll:": "menu.minimizeAll",
        "performZoom:": "menu.zoom",
        "arrangeInFront:": "menu.bringAllToFront"
    ]

    private static let windowKeys: Set<String> = [
        "menu.close", "menu.minimize", "menu.minimizeAll", "menu.zoom", "menu.zoomAll",
        "menu.fill", "menu.center", "menu.moveAndResize", "menu.fullScreenTile",
        "menu.addWindowToSet", "menu.removeWindowFromSet", "menu.bringAllToFront",
        "menu.halves", "menu.left", "menu.right", "menu.top", "menu.bottom", "menu.quarters",
        "menu.topLeft", "menu.topRight", "menu.bottomLeft", "menu.bottomRight", "menu.arrange",
        "menu.leftAndRight", "menu.rightAndLeft", "menu.topAndBottom", "menu.bottomAndTop",
        "menu.returnToPreviousSize", "menu.tileWindowToLeft", "menu.tileWindowToRight",
        "menu.enterFullScreen", "menu.exitFullScreen"
    ]
    private static let commandKeys: Set<String> = [
        "app.about", "about.checkUpdates", "menu.quit",
        "menu.guide", "about.visitWebsite", "menu.github",
        "menu.services", "menu.hide", "menu.hideOthers", "menu.showAll"
    ]
    private static let serviceKeys: Set<String> = ["menu.servicesDevelopment", "menu.servicesSettings"]
    private static let removedKeys: Set<String> = ["menu.edit", "menu.view", "menu.format"]
    private static let titleKeys = L10n.keysByTranslation(
        Array(windowKeys.union(commandKeys).union(serviceKeys).union(removedKeys)) + ["menu.window", "menu.help"]
    )

    static func apply(to bar: NSMenu, windows: NSMenu?, help: NSMenu?, services: NSMenu?) {
        for entry in bar.items {
            guard let menu = entry.submenu else { continue }
            let key = titleKeys[entry.title] ?? titleKeys[menu.title]
            if menu === windows || key == "menu.window" {
                rename(entry, key: "menu.window")
                localizeWindowMenu(menu)
                continue
            }
            if menu === help || key == "menu.help" {
                rename(entry, key: "menu.help")
            } else if removedKeys.contains(key ?? "") ||
                        menu.items.contains(where: { $0.action == #selector(NSText.copy(_:)) }) {
                bar.removeItem(entry)
                continue
            }
            localizeCommands(in: menu, services: services)
        }
    }

    private static func localizeCommands(in menu: NSMenu, services: NSMenu?) {
        for item in menu.items where !item.isSeparatorItem {
            if let submenu = item.submenu, submenu === services || titleKeys[item.title] == "menu.services" {
                rename(item, key: "menu.services")
                localizeServices(in: submenu)
            } else if let action = item.action, let key = actionKeys[NSStringFromSelector(action)] {
                rename(item, key: key)
            } else if let key = titleKeys[item.title], commandKeys.contains(key) {
                rename(item, key: key)
            }
        }
    }

    // AppKit 会在展开「服务」时重建内容，只改系统分组和设置入口，保留第三方服务原名。
    private static func localizeServices(in menu: NSMenu) {
        for item in menu.items where !item.isSeparatorItem {
            let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "...", with: "…")
            guard let key = titleKeys[title], serviceKeys.contains(key) else { continue }
            if key == "menu.servicesDevelopment", !item.isSectionHeader, item.isEnabled, item.action != nil { continue }
            rename(item, key: key)
        }
    }

    private static func localizeWindowMenu(_ menu: NSMenu) {
        for item in menu.items where !item.isSeparatorItem { localizeWindowItem(item) }
    }

    private static func localizeWindowItem(_ item: NSMenuItem) {
        // 不翻译窗口列表中的用户标题（即使窗口恰好叫 “Left”）。
        guard item.action != #selector(NSWindow.makeKeyAndOrderFront(_:)),
              !(item.representedObject is NSWindow) else { return }
        if let key = titleKeys[item.title], windowKeys.contains(key) {
            rename(item, key: key)
        } else if let action = item.action, let key = actionKeys[NSStringFromSelector(action)] {
            rename(item, key: key)
        }
        if let submenu = item.submenu { localizeWindowMenu(submenu) }
    }

    private static func rename(_ item: NSMenuItem, key: String) {
        let title = key == "menu.hide" ? L10n.t(key, ["app": L10n.t("app.title")]) : L10n.t(key)
        guard title != key else { return }
        if item.title != title { item.title = title }
        if let submenu = item.submenu, submenu.title != title { submenu.title = title }
    }
}
