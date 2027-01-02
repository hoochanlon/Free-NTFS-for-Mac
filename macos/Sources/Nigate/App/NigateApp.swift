import SwiftUI
import AppKit

/// `--lite` 选择版本，`--fresh` 选择本次启动的临时配置，两者可以任意组合。
enum NigateLaunchOptions {
    private static func hasFlag(_ flag: String, in arguments: [String]) -> Bool {
        arguments.dropFirst().contains { $0.caseInsensitiveCompare(flag) == .orderedSame }
    }

    static func includesGuide(arguments: [String], guideResourceAvailable: Bool) -> Bool {
        guideResourceAvailable && !hasFlag("--lite", in: arguments)
    }

    // 只接受启动器规范化后的单独选项；安装不经过可由网页打开的 URL 路由。
    static func installsDependencies(arguments: [String]) -> Bool {
        arguments.count == 2 && arguments[1] == "--install-deps"
    }

    static func usesFreshProfile(arguments: [String]) -> Bool {
        hasFlag("--fresh", in: arguments)
    }
}

/// swift run 可读取完整构建配置；两版成品仅在 Info.plist 中保留运行时需要的开关。
@MainActor
enum NigateBuildConfig {
    static let swiftPMFlags: [String: Any]? = {
        guard let url = Bundle.module.url(forResource: "BuildConfig", withExtension: "plist") else { return nil }
        guard let data = try? Data(contentsOf: url),
              let flags = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return [:] }
        return flags
    }()

    // 打包时会移除 BuildConfig.plist；即使误带了它，也不能把 .app 当成源码版。
    static let isSwiftPM = Bundle.main.bundleURL.pathExtension.lowercased() != "app" && swiftPMFlags != nil

    // .app 以打包身份为准，避免完整版临时使用 --lite 时下载成 Lite 安装包。
    static func usesLitePackage(hasGuide: Bool) -> Bool {
        if !isSwiftPM, let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String {
            return name == "Nigate Lite"
        }
        return !hasGuide
    }

    private static func updateSetting(_ key: String) -> String? {
        if isSwiftPM { return swiftPMFlags?[key] as? String }
        return Bundle.main.object(forInfoDictionaryKey: key) as? String
    }

    static var guideMode: GuidePackMode {
        if isSwiftPM {
            return GuidePackMode.resolve(swiftPMFlags ?? [:])
        }
        return GuidePackMode.resolve(Bundle.main.infoDictionary ?? [:])
    }

    static let downloadsUpdates = updateSetting("UpdateMode") == "download"
    static let updatePublicKey = updateSetting("UpdatePublicKey") ?? ""

    private static func boolSetting(_ key: String, default fallback: Bool) -> Bool {
        Bundle.main.object(forInfoDictionaryKey: key) as? Bool ?? swiftPMFlags?[key] as? Bool ?? fallback
    }

    static let highlightNigateTextOnUpdate = boolSetting("HighlightNigateTextOnUpdate", default: false)
    static let allowHelpTextSelection = boolSetting("AllowHelpTextSelection", default: true)
}

/// SwiftPM 直接运行可执行文件，不经过打包版的 shell 启动器，也不管理全局命令链接。
enum SwiftPMCommand: Equatable {
    case open(AppTab?), help, version, installDependencies, uninstallDependencies(UninstallOptions), invalid
    #if DEBUG
    case previewAlerts
    #endif

    static let helpCommand = "swift run nigate --help"
    @MainActor static let current = NigateBuildConfig.isSwiftPM ? SwiftPMCommand(arguments: CommandLine.arguments) : nil

    init(arguments: [String]) {
        #if DEBUG
        if arguments.dropFirst().elementsEqual(["--preview-alerts"]) {
            self = .previewAlerts
            return
        }
        #endif
        // 依赖修改只允许独立命令，不能通过剥离 --lite / --fresh 等参数变成有效请求。
        var args = arguments
        if args.count > 1 {
            switch args[1] {
            case "-i": args[1] = "--install-deps"
            case "-u": args[1] = "--uninstall-deps"
            default: break
            }
        }
        if NigateLaunchOptions.installsDependencies(arguments: args) {
            self = .installDependencies
        } else if let options = UninstallOptions(arguments: args) {
            self = .uninstallDependencies(options)
        } else {
            let flags = args.dropFirst().filter { !["--lite", "--fresh"].contains($0.lowercased()) }
            switch flags {
            case []: self = .open(nil)
            case ["--devices"], ["-d"]: self = .open(.devices)
            case ["--settings"], ["-s"]: self = .open(.settings)
            case ["--help"], ["-h"]: self = .help
            case ["--version"], ["-v"]: self = .version
            default: self = .invalid
            }
        }
    }

    var tab: AppTab? {
        if case .open(let tab) = self { return tab }
        return nil
    }

    static var usage: String {
        let options = """
        swift run nigate [--lite] [--fresh]
          -d, --devices          \(L10n.t("tabs.devices"))
          -s, --settings         \(L10n.t("tabs.settings"))
          -i, --install-deps     \(L10n.t("dependencies.autoInstall"))
          -u, --uninstall-deps   \(L10n.t("settings.commandLineTool.uninstall")): ntfs-3g, macFUSE, fswatch
                                 [--with-homebrew] [--with-clt]
          -h, --help             \(L10n.t("menu.help"))
          -v, --version          \(L10n.t("about.version")) \(appVersion)
        """
        #if DEBUG
        return options + "\n  --preview-alerts       \(L10n.t("dialog.previewTitle"))"
        #else
        return options
        #endif
    }

    @MainActor
    func handleBeforeLaunch() {
        switch self {
        case .open: return
        #if DEBUG
        case .previewAlerts:
            AlertPreviewApp.main()
            exit(0)
        #endif
        case .installDependencies: Installer.runInCurrentTerminal()
        case .uninstallDependencies(let options): Uninstaller.runInCurrentTerminal(.dependencies(options))
        case .version:
            print("Nigate \(appVersion)")
            exit(0)
        case .help, .invalid:
            L10n.apply(Installer.terminalLanguage(environment: ProcessInfo.processInfo.environment))
            if self == .invalid {
                FileHandle.standardError.write(Data("\(Self.usage)\n".utf8))
                exit(64)
            }
            print(Self.usage)
            exit(0)
        }
    }
}

// swift run 直接启动 SwiftPM 的可执行文件。系统文件选择器还会检查主程序旁的
// .lproj，不能只依赖嵌入的 Info.plist 或 Nigate_Nigate.bundle 内的 JSON。
@main
enum NigateLauncher {
    @MainActor
    static func main() {
        if let command = SwiftPMCommand.current {
            command.handleBeforeLaunch()
        } else if NigateLaunchOptions.installsDependencies(arguments: CommandLine.arguments) {
            Installer.runInCurrentTerminal()
        } else if let flag = CommandLine.arguments.dropFirst().first, UninstallRequest.flags.contains(flag) {
            guard let request = UninstallRequest(arguments: CommandLine.arguments) else { exit(64) }
            Uninstaller.runInCurrentTerminal(request)
        }
        prepareSwiftPMLocalizations()
        NigateApp.main()
    }

    private static func prepareSwiftPMLocalizations() {
        let bundle = Bundle.main
        let files = FileManager.default
        guard bundle.bundleURL.pathExtension != "app",
              let directory = bundle.executableURL?.deletingLastPathComponent(),
              files.fileExists(atPath: directory.appendingPathComponent("Nigate_Nigate.bundle").path),
              let languages = bundle.infoDictionary?["CFBundleLocalizations"] as? [String] else { return }

        for language in languages {
            let url = directory.appendingPathComponent("\(language).lproj", isDirectory: true)
            do {
                try files.createDirectory(at: url, withIntermediateDirectories: true)
            } catch {
                NSLog("Cannot prepare SwiftPM localization %@: %@", language, error.localizedDescription)
            }
        }
    }
}

struct NigateApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.openWindow) private var openWindow
    // 模型由窗口内容观察。场景只持有引用，否则每次切换标签、扫描设备都会重算菜单。
    private let model = AppModel(guideMode: NigateBuildConfig.guideMode)
    private let commandLineTool = CommandLineToolUI()
    @State private var commandTitles = CommandTitles()

    // 只让语言变化更新 SwiftUI 的命令源，避免打开菜单时用上一次的文案覆盖当前语言。
    private struct CommandTitles: Equatable {
        let about = L10n.t("app.about")
        let checkUpdates = L10n.t("about.checkUpdates")
        let quit = L10n.t("menu.quit")
        let guide = L10n.t("menu.guide")
        let visitWebsite = L10n.t("about.visitWebsite")
        let github = L10n.t("menu.github")
    }

    var body: some Scene {
        Window("Nigate", id: "main") {
            RootView()
                .environmentObject(model)
                .environmentObject(commandLineTool)
                .nigateDisableFullScreen()
                .onReceive(model.$languageStamp) { _ in
                    let titles = CommandTitles()
                    if commandTitles != titles { commandTitles = titles }
                    appDelegate.menuLocalization.refresh()
                }
                .task {
                    model.noteMainWindowOnScreen()
                    // 托盘是第一帧 UI，不能等依赖探测 / 设备扫描结束。
                    TrayController.shared.attach(model)
                    model.startBootstrap()
                    commandLineTool.checkFirstLaunch(model: model)
                }
        }
        .defaultSize(width: WindowLayout.width, height: WindowLayout.minHeight)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .onChange(of: ObjectIdentifier(model), initial: true) {
            // URL 冷启动时主窗口可能还没创建，先绑定打开窗口的动作，再交付待处理的路由。
            model.bindOpenMainWindow { [openWindow] in openWindow(id: "main") }
            appDelegate.model = model
        }
        .commands {
            CommandGroup(replacing: .undoRedo) {}
            CommandGroup(replacing: .pasteboard) {}
            CommandGroup(replacing: .textEditing) {}
            CommandGroup(replacing: .toolbar) {}
            CommandGroup(replacing: .sidebar) {}
            CommandGroup(replacing: .appInfo) {
                Button(commandTitles.about) { model.aboutOpen = true }
                Button(commandTitles.checkUpdates) {
                    Task { await model.checkUpdates() }
                }
            }
            CommandGroup(replacing: .appTermination) {
                Button(commandTitles.quit) { model.requestQuit() }
                    .keyboardShortcut("q")
            }
            CommandGroup(replacing: .help) {
                if model.hasGuide {
                    Button(commandTitles.guide) { model.setTab(.help) }
                }
                Button(commandTitles.visitWebsite) {
                    if let url = URL(string: nigateWebsite) { NSWorkspace.shared.open(url) }
                }
                Button(commandTitles.github) {
                    if let url = URL(string: githubRepo + "/issues") { NSWorkspace.shared.open(url) }
                }
            }
        }
    }
}
