import SwiftUI
import AppKit

@main
struct NigateApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.openWindow) private var openWindow
    // 模型由窗口内容观察。场景只持有引用，否则每次切换标签、扫描设备都会重算菜单。
    private let model = AppModel()
    @State private var commandTitles = CommandTitles()

    // 只让语言变化更新 SwiftUI 的命令源，避免打开菜单时用上一次的文案覆盖当前语言。
    private struct CommandTitles: Equatable {
        let about = L10n.t("app.about")
        let quit = L10n.t("menu.quit")
        let guide = L10n.t("menu.guide")
        let github = L10n.t("menu.github")
    }

    var body: some Scene {
        Window("Nigate", id: "main") {
            RootView()
                .environmentObject(model)
                .nigateDisableFullScreen()
                .onReceive(model.$languageStamp) { _ in
                    let titles = CommandTitles()
                    if commandTitles != titles { commandTitles = titles }
                    appDelegate.menuLocalization.refresh()
                }
                .task {
                    appDelegate.model = model
                    model.bindOpenMainWindow { openWindow(id: "main") }
                    model.noteMainWindowOnScreen()
                    // 托盘是第一帧 UI，不能等依赖探测 / 设备扫描结束。
                    TrayController.shared.attach(model)
                    await model.bootstrap()
                }
        }
        .defaultSize(width: WindowLayout.width, height: WindowLayout.minHeight)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .undoRedo) {}
            CommandGroup(replacing: .pasteboard) {}
            CommandGroup(replacing: .textEditing) {}
            CommandGroup(replacing: .toolbar) {}
            CommandGroup(replacing: .sidebar) {}
            CommandGroup(replacing: .appInfo) {
                Button(commandTitles.about) { model.aboutOpen = true }
            }
            CommandGroup(replacing: .appTermination) {
                Button(commandTitles.quit) { model.requestQuit() }
                    .keyboardShortcut("q")
            }
            CommandGroup(replacing: .help) {
                Button(commandTitles.guide) { model.setTab(.help) }
                Button(commandTitles.github) {
                    if let url = URL(string: githubRepo + "/issues") { NSWorkspace.shared.open(url) }
                }
            }
        }
    }
}
