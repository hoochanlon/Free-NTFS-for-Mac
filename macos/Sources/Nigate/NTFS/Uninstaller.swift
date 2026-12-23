import CryptoKit
import Darwin
import Foundation

enum UninstallRequest: Equatable {
    case dependencies(UninstallOptions), cli, application

    static let flags = ["--uninstall-deps", "--uninstall-cli", "--uninstall"]

    init?(arguments: [String]) {
        if let options = UninstallOptions(arguments: arguments) {
            self = .dependencies(options)
        } else if arguments.count == 2, arguments[1] == "--uninstall-cli" {
            self = .cli
        } else if arguments.count == 2, arguments[1] == "--uninstall" {
            self = .application
        } else {
            return nil
        }
    }
}

struct UninstallOptions: Equatable {
    let homebrew: Bool
    let clt: Bool

    init() {
        homebrew = false
        clt = false
    }

    init?(arguments: [String]) {
        guard arguments.dropFirst().first == "--uninstall-deps" else { return nil }
        let flags = Set(arguments.dropFirst(2))
        guard flags.count == arguments.count - 2,
              flags.isSubset(of: ["--with-homebrew", "--with-clt"]) else { return nil }
        homebrew = flags.contains("--with-homebrew")
        clt = flags.contains("--with-clt")
    }
}

/// 只从终端入口调用。测试注入命令、文件检查和输入，不接触本机的软件包。
struct Uninstaller {
    let language: AppLanguage
    let exists: (String) -> Bool
    let drivers: () throws -> [String]
    let answer: (String) -> String?
    let loadHomebrewScript: () throws -> String
    let command: (_ path: String, _ args: [String], _ capture: Bool) throws -> String

    @MainActor
    static func runInCurrentTerminal(_ request: UninstallRequest) -> Never {
        guard isatty(STDIN_FILENO) == 1, isatty(STDERR_FILENO) == 1, geteuid() != 0 else {
            FileHandle.standardError.write(Data("nigate: run the uninstall command in a terminal without sudo.\n".utf8))
            exit(1)
        }
        let uninstaller = Uninstaller(
            language: Installer.terminalLanguage(environment: ProcessInfo.processInfo.environment),
            exists: FileManager.default.fileExists(atPath:), drivers: mountedDrivers,
            answer: { prompt in
                FileHandle.standardError.write(Data("\(prompt) [y/N] ".utf8))
                return readLine()
            }, loadHomebrewScript: downloadHomebrewScript, command: execute
        )
        L10n.apply(uninstaller.language)
        do {
            switch request {
            case let .dependencies(options):
                try uninstaller.run(options)
                print(uninstaller.messages.done)
            case .cli:
                try CommandLineTool().uninstall()
                print(L10n.t("settings.commandLineTool.removed"))
            case .application:
                let removed = try ApplicationUninstaller.current().run(using: uninstaller)
                print(L10n.t(removed ? "settings.commandLineTool.removed" : "settings.commandLineTool.cancelled"))
            }
            exit(0)
        } catch is CancellationError {
            print(L10n.t("settings.commandLineTool.cancelled"))
            exit(1)
        } catch {
            FileHandle.standardError.write(Data("nigate: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }

    // MountTable 仅列 /Volumes 下的磁盘分区。这里还要保护 SSHFS 等非磁盘挂载。
    private static func mountedDrivers() throws -> [String] {
        var table: UnsafeMutablePointer<statfs>?
        let count = getmntinfo(&table, MNT_NOWAIT)
        guard count > 0, let table else { throw AppError.failed("Cannot read mount table.") }
        return (0..<Int(count)).map { index in
            withUnsafeBytes(of: table[index].f_fstypename) {
                String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
            }
        }
    }

    func checkVolumes() throws {
        if try drivers().contains(where: DiskSafety.isFuseDriver) {
            throw AppError.failed(messages.busy)
        }
    }

    func confirm(_ prompt: String) -> Bool {
        guard let input = answer(prompt) else { return false }
        return ["y", "yes"].contains(input.trimmingCharacters(in: .whitespaces).lowercased())
    }

    func run(_ options: UninstallOptions) throws {
        try checkVolumes()
        // 与安装流程选择同一个前缀，不遍历删除另一套 Intel / Apple Silicon 软件包。
        let prefix = ["/opt/homebrew", "/usr/local"].first { exists("\($0)/bin/brew") }
        if let prefix {
            let brew = "\(prefix)/bin/brew"
            let actual = try command(brew, ["--prefix"], true).trimmingCharacters(in: .whitespacesAndNewlines)
            guard actual == prefix else { throw AppError.failed("Unexpected Homebrew prefix: \(actual)") }
            let formulae = try command(brew, ["list", "--formula", "-1"], true).split(whereSeparator: \.isNewline)
            let casks = try command(brew, ["list", "--cask", "-1"], true).split(whereSeparator: \.isNewline)
            // 不绕过 Homebrew 的反向依赖检查；遇到失败立即停止，不继续删除共享工具。
            for name in ["ntfs-3g-mac", "ntfs-3g", "fswatch"] where formulae.contains(Substring(name)) {
                try checkVolumes()
                _ = try command(brew, ["uninstall", "--formula", name], false)
            }
            if casks.contains("macfuse") {
                try checkVolumes()
                _ = try command(brew, ["uninstall", "--cask", "macfuse"], false)
            }
        }
        try removeStandaloneFuse()

        if options.homebrew, let prefix, confirm("\(prefix): \(messages.homebrew)") {
            try removeHomebrew(prefix)
        }
        // 只删除 Apple 独立安装包的固定目录，不使用 xcode-select -p（可能指向 Xcode.app）。
        let clt = "/Library/Developer/CommandLineTools"
        if options.clt, exists(clt), confirm("\(clt): \(messages.clt)") {
            _ = try command("/usr/bin/sudo", ["/bin/rm", "-rf", clt], false)
        }
    }

    private func removeStandaloneFuse() throws {
        let bundle = "/Library/Filesystems/macfuse.fs"
        guard exists(bundle) else { return }
        let resources = bundle + "/Contents/Resources/"
        let tools = ["uninstall_macfuse", "uninstall_macfuse.sh"].map { resources + $0 }
        guard let tool = tools.first(where: exists) else {
            throw AppError.failed("macFUSE: use the vendor uninstaller for \(bundle).")
        }
        try checkVolumes()
        _ = try command("/usr/bin/sudo", [tool], false)
    }

    private func removeHomebrew(_ prefix: String) throws {
        // 不要管道执行网络响应。只运行校验过的固定版本，并且只处理提示中列出的前缀。
        let script = try loadHomebrewScript()
        try checkVolumes()
        _ = try command("/bin/bash", ["-c", script, "uninstall.sh", "--path=\(prefix)", "--force"], false)
    }

    private static func downloadHomebrewScript() throws -> String {
        let url = "https://raw.githubusercontent.com/Homebrew/install/d17e74230425aaad45f4c5da9c7d563744cb9b80/uninstall.sh"
        let script = try execute("/usr/bin/curl", ["-q", "-fsS", "--connect-timeout", "15", "--max-time", "90", url], true)
        let digest = SHA256.hash(data: Data(script.utf8)).map { String(format: "%02x", $0) }.joined()
        guard digest == "135878e8e970e0ae72db8ee68b18a6cc99a1a43423a679d82b26943171acbb05" else {
            throw AppError.failed("Homebrew uninstall.sh: SHA-256 mismatch.")
        }
        return script
    }

    // 仅捕获查询结果，卸载器与 sudo 的输出和授权提示直接交给当前终端。
    private static func execute(_ path: String, _ args: [String], _ capture: Bool) throws -> String {
        guard Shell.trustedExecutable(path) != nil else { throw AppError.missingTool(path) }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        var env = Shell.environment
        env["USER"] = NSUserName()
        env["LC_ALL"] = "en_US.UTF-8"
        env["HOMEBREW_NO_AUTO_UPDATE"] = "1"
        env["HOMEBREW_NO_AUTOREMOVE"] = "1"
        process.environment = env
        let pipe = capture ? Pipe() : nil
        if let pipe { process.standardOutput = pipe }
        try process.run()
        let data = pipe?.fileHandleForReading.readDataToEndOfFile() ?? Data()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw AppError.failed("\(path): exit \(process.terminationStatus)")
        }
        return String(decoding: data, as: UTF8.self)
    }

    private var messages: (busy: String, homebrew: String, clt: String, done: String) {
        switch language {
        case .zhCN:
            ("请先弹出所有正在使用的 FUSE 卷，再重新运行。",
             "卸载 Homebrew？这也会删除该目录下由 Homebrew 安装的其他软件包。",
             "卸载独立的 Xcode 命令行工具？这可能影响 Homebrew、Git 和编译工具，不会删除 Xcode。",
             "卸载流程已完成。")
        case .zhTW:
            ("請先退出所有使用中的 FUSE 卷宗，再重新執行。",
             "移除 Homebrew？也會刪除此目錄下由 Homebrew 安裝的其他套件。",
             "移除獨立的 Xcode 命令列工具？這可能影響 Homebrew、Git 和編譯工具，不會刪除 Xcode。",
             "移除程序已完成。")
        case .ja:
            ("すべての FUSE ボリュームを取り出してから再実行してください。",
             "Homebrew を削除しますか？この場所にインストールした他のパッケージも削除されます。",
             "単体の Xcode Command Line Tools を削除しますか？Homebrew、Git、ビルドに影響することがあります。Xcode は残ります。",
             "削除処理が完了しました。")
        case .ko:
            ("모든 FUSE 볼륨을 추출한 후 다시 실행하세요.",
             "Homebrew를 제거할까요? 이 경로에 설치된 다른 패키지도 삭제됩니다.",
             "독립형 Xcode Command Line Tools를 제거할까요? Homebrew, Git, 빌드에 영향을 줄 수 있습니다. Xcode는 유지됩니다.",
             "제거 작업이 완료되었습니다.")
        case .de:
            ("Werfen Sie zuerst alle FUSE-Volumes aus und versuchen Sie es erneut.",
             "Homebrew entfernen? Andere hier installierte Homebrew-Pakete werden ebenfalls gelöscht.",
             "Separate Xcode Command Line Tools entfernen? Das kann Homebrew, Git und Builds beeinträchtigen. Xcode bleibt erhalten.",
             "Deinstallation abgeschlossen.")
        case .fr:
            ("Éjectez tous les volumes FUSE avant de réessayer.",
             "Désinstaller Homebrew ? Les autres paquets installés ici par Homebrew seront aussi supprimés.",
             "Désinstaller les outils en ligne de commande Xcode autonomes ? Cela peut affecter Homebrew, Git et la compilation. Xcode sera conservé.",
             "Désinstallation terminée.")
        case .esMX:
            ("Expulsa todos los volúmenes FUSE antes de volver a intentarlo.",
             "¿Desinstalar Homebrew? También se eliminarán los demás paquetes instalados aquí con Homebrew.",
             "¿Desinstalar las herramientas de línea de comandos independientes de Xcode? Puede afectar a Homebrew, Git y la compilación. Xcode se conservará.",
             "Desinstalación finalizada.")
        case .ptBR:
            ("Ejete todos os volumes FUSE antes de tentar novamente.",
             "Desinstalar o Homebrew? Os demais pacotes instalados aqui pelo Homebrew também serão removidos.",
             "Desinstalar as ferramentas de linha de comando avulsas do Xcode? Isso pode afetar o Homebrew, o Git e a compilação. O Xcode será mantido.",
             "Desinstalação concluída.")
        case .ru:
            ("Извлеките все тома FUSE и повторите попытку.",
             "Удалить Homebrew? Другие пакеты, установленные здесь через Homebrew, тоже будут удалены.",
             "Удалить отдельные Xcode Command Line Tools? Это может повлиять на Homebrew, Git и сборку проектов. Xcode останется.",
             "Удаление завершено.")
        case .uk:
            ("Вийміть усі томи FUSE та повторіть спробу.",
             "Видалити Homebrew? Інші пакети, встановлені тут через Homebrew, також буде видалено.",
             "Видалити окремі Xcode Command Line Tools? Це може вплинути на Homebrew, Git і збирання проєктів. Xcode залишиться.",
             "Видалення завершено.")
        case .system, .en:
            ("Eject all FUSE volumes before trying again.",
             "Uninstall Homebrew? This also removes other Homebrew packages installed here.",
             "Remove standalone Xcode Command Line Tools? This may affect Homebrew, Git and builds. Xcode will be kept.",
             "Uninstall process complete.")
        }
    }
}
