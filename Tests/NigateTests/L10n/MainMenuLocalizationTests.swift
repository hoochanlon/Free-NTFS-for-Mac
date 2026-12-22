import AppKit
import XCTest
@testable import Nigate

final class MainMenuLocalizationTests: XCTestCase {
    @MainActor
    private func addMenu(_ title: String, to parent: NSMenu) -> NSMenu {
        let menu = NSMenu(title: title)
        parent.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = menu
        return menu
    }

    @MainActor
    func testChineseSystemWindowArrangementTitlesSwitchToEnglish() async {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        L10n.apply(.en)
        let bar = NSMenu()
        let windows = addMenu("Window", to: bar)
        let resize = addMenu("Move & Resize", to: windows)
        let chinese = ["左侧与右侧", "右侧与左侧", "顶部与底部", "底部与顶部", "恢复上一个大小"]
        let english = ["Left & Right", "Right & Left", "Top & Bottom", "Bottom & Top", "Return to Previous Size"]
        for title in chinese { resize.addItem(withTitle: title, action: nil, keyEquivalent: "") }
        MainMenuLocalization.apply(to: bar, windows: windows, help: nil, services: nil)
        XCTAssertEqual(resize.items.map(\.title), english)
        L10n.apply(.zhCN)
        MainMenuLocalization.apply(to: bar, windows: windows, help: nil, services: nil)
        XCTAssertEqual(resize.items.map(\.title), chinese)
    }

    @MainActor
    func testApplicationAndHelpFollowLanguageAfterSystemRewrites() async {
        let application = NSApplication.shared
        let previousBar = application.mainMenu
        let previousHelp = application.helpMenu
        let previousLanguage = L10n.language
        defer {
            application.mainMenu = previousBar
            application.helpMenu = previousHelp
            L10n.apply(previousLanguage)
        }
        L10n.apply(.zhCN)
        let bar = NSMenu()
        let app = addMenu("Nigate", to: bar)
        let about = app.addItem(withTitle: "About", action: nil, keyEquivalent: "")
        let checkUpdates = app.addItem(withTitle: "Check for Updates", action: nil, keyEquivalent: "")
        let services = addMenu("Services", to: app)
        let hide = app.addItem(withTitle: "Hide Nigate", action: nil, keyEquivalent: "h")
        let others = app.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        let show = app.addItem(withTitle: "Show All", action: nil, keyEquivalent: "")
        let quit = app.addItem(withTitle: "Quit", action: nil, keyEquivalent: "q")
        let help = addMenu("Help", to: bar)
        let guide = help.addItem(withTitle: "指南手册", action: nil, keyEquivalent: "")
        let website = help.addItem(withTitle: "访问官网", action: nil, keyEquivalent: "")
        let github = help.addItem(withTitle: "反馈到 GitHub Issue", action: nil, keyEquivalent: "")
        application.mainMenu = bar
        application.helpMenu = help
        let localization = MainMenuLocalization()
        localization.refresh()
        let searchMenu = application.helpMenu
        XCTAssertNotNil(searchMenu)
        XCTAssertNil(searchMenu?.supermenu)
        XCTAssertTrue(help.supermenu === bar)
        XCTAssertEqual(help.items, [guide, website, github])
        XCTAssertEqual([hide.title, others.title, show.title], ["隐藏Nigate", "隐藏其他", "全部显示"])

        // SwiftUI 更新命令时可能把搜索框重新挂回同一菜单栏。
        application.helpMenu = help
        localization.refreshIfNeeded()
        XCTAssertTrue(application.helpMenu === searchMenu)
        XCTAssertEqual(help.items, [guide, website, github])

        // 模拟 AppKit 校验命令和 SwiftUI 延迟插入格式菜单。
        hide.title = "Hide Nigate"
        others.title = "Hide Others"
        show.title = "Show All"
        let format = addMenu("Format", to: bar)
        localization.refreshIfNeeded()
        XCTAssertNil(format.supermenu)
        XCTAssertEqual([hide.title, others.title, show.title], ["隐藏Nigate", "隐藏其他", "全部显示"])
        XCTAssertEqual(others.action, #selector(NSApplication.hideOtherApplications(_:)))
        XCTAssertEqual(hide.keyEquivalent, "h")

        // 服务分组在第一次展开后才出现，系统还可能在下次打开时恢复原文。
        let development = NSMenuItem.sectionHeader(title: "开发")
        services.addItem(development)
        let provider = services.addItem(withTitle: "Activity Monitor", action: nil, keyEquivalent: "")
        let serviceSettings = services.addItem(withTitle: "服务设置…", action: nil, keyEquivalent: "")
        for language in [AppLanguage.en, .de, .ru, .uk, .esMX, .ptBR, .fr, .ja, .zhTW, .zhCN] {
            L10n.apply(language)
            localization.refresh()
            XCTAssertEqual(development.title, L10n.t("menu.servicesDevelopment"))
            XCTAssertEqual(serviceSettings.title, L10n.t("menu.servicesSettings"))
            if language == .en {
                development.title = "开发"
                serviceSettings.title = "服务设置..."
                XCTAssertEqual(development.title, "Development")
                XCTAssertEqual(serviceSettings.title, "Services Settings…")
            }
            XCTAssertEqual(provider.title, "Activity Monitor")
            // 旧命令在切换后再次写入，不能把菜单拉回上一种语言。
            guide.title = "指南手册"
            website.title = "访问官网"
            github.title = "反馈到 GitHub Issue"
            XCTAssertEqual(guide.title, L10n.t("menu.guide"))
            XCTAssertEqual(website.title, L10n.t("about.visitWebsite"))
            XCTAssertEqual(github.title, L10n.t("menu.github"))
            XCTAssertEqual(about.title, L10n.t("app.about"))
            XCTAssertEqual(checkUpdates.title, L10n.t("about.checkUpdates"))
            XCTAssertEqual(quit.title, L10n.t("menu.quit"))
            XCTAssertEqual(services.title, L10n.t("menu.services"))
            XCTAssertEqual(hide.title, L10n.t("menu.hide", ["app": "Nigate"]))
            XCTAssertEqual(others.title, L10n.t("menu.hideOthers"))
            XCTAssertEqual(show.title, L10n.t("menu.showAll"))
        }
    }

    @MainActor
    func testMenuRemovalAndWindowCommandsAcrossLanguages() async {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        L10n.apply(.en)
        let bar = NSMenu()
        let app = addMenu("Nigate", to: bar)
        let edit = addMenu("Edit", to: bar)
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        let view = addMenu("View", to: bar)
        let windows = addMenu("Window", to: bar)
        let help = addMenu("Help", to: bar)
        let close = windows.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let resize = addMenu("Move & Resize", to: windows)
        let header = NSMenuItem.sectionHeader(title: "Halves")
        resize.addItem(header)
        let tile = resize.addItem(withTitle: "Top Left", action: nil, keyEquivalent: "")
        let window = windows.addItem(withTitle: "Left", action: #selector(NSWindow.makeKeyAndOrderFront(_:)), keyEquivalent: "")
        let unknown = windows.addItem(withTitle: "Custom", action: nil, keyEquivalent: "")

        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            MainMenuLocalization.apply(to: bar, windows: windows, help: help, services: nil)
            XCTAssertNil(edit.supermenu)
            XCTAssertNil(view.supermenu)
            XCTAssertEqual(bar.items.compactMap(\.submenu), [app, windows, help])
            XCTAssertEqual(close.title, L10n.t("menu.close"))
            XCTAssertEqual(close.action, #selector(NSWindow.performClose(_:)))
            XCTAssertEqual(close.keyEquivalent, "w")
            XCTAssertEqual(resize.title, L10n.t("menu.moveAndResize"))
            XCTAssertEqual(resize.supermenu?.item(at: 1)?.title, resize.title)
            XCTAssertEqual(header.title, L10n.t("menu.halves"))
            XCTAssertEqual(tile.title, L10n.t("menu.topLeft"))
            XCTAssertEqual(window.title, "Left")
            XCTAssertEqual(unknown.title, "Custom")
        }
    }
}
