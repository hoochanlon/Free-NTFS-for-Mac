import XCTest
@testable import Nigate

final class InstallerCopyTests: XCTestCase {
    func testOneClickScopeCoversFullChain() {
        for language in AppLanguage.allCases where language != .system {
            let copy = InstallerCopy.resolve(language)
            XCTAssertTrue(copy.scope.contains("MacFUSE"), "\(language)")
            XCTAssertTrue(copy.scope.contains("ntfs-3g"), "\(language)")
            XCTAssertTrue(copy.scope.contains("Homebrew"), "\(language)")
            XCTAssertTrue(copy.scope.contains("Xcode"), "\(language)")
            XCTAssertTrue(copy.installingCLT.contains("Xcode") || copy.installingCLT.contains("Command Line"), "\(language)")
            XCTAssertTrue(copy.installingBrew.contains("Homebrew"), "\(language)")
            XCTAssertFalse(copy.scope.isEmpty, "\(language)")
        }
    }

    func testGeneratedScriptUsesFrenchInstallationMessages() {
        let script = Installer.dependencyScript(language: .fr)
        XCTAssertTrue(script.contains("Installation des outils Xcode Command Line Tools"))
        XCTAssertTrue(script.contains("Installation de Homebrew"))
    }

    func testTerminalInstallationUsesTerminalLocale() {
        XCTAssertEqual(Installer.terminalLanguage(environment: ["LANG": "zh_CN.UTF-8"]), .zhCN)
        XCTAssertEqual(Installer.terminalLanguage(environment: ["LC_ALL": "", "LC_MESSAGES": "zh_TW.UTF-8", "LANG": "en_US"]), .zhTW)
        XCTAssertEqual(Installer.terminalLanguage(environment: ["LC_ALL": "ja_JP.UTF-8", "LC_MESSAGES": "fr"]), .ja)
        XCTAssertEqual(Installer.terminalLanguage(environment: ["LANG": "C"]), .en)
        XCTAssertEqual(Installer.terminalLanguage(environment: [:]), .en)
    }

    func testTerminalScriptDoesNotDeleteArgvZeroOrWaitForReturn() throws {
        for language in AppLanguage.allCases where language != .system {
            let gui = Installer.dependencyScript(language: language)
            let cli = Installer.dependencyScript(language: language, inCurrentTerminal: true)
            XCTAssertTrue(gui.contains(#"rm -f "$0""#))
            XCTAssertTrue(gui.contains("read -r"))
            XCTAssertFalse(cli.contains("$0"))
            XCTAssertFalse(cli.contains("read -r"))
            XCTAssertFalse(cli.contains("NONINTERACTIVE=1"))
            XCTAssertFalse(cli.contains("spctl"))
            for dependency in ["xcode-select --install", "Homebrew/install", "macfuse", "ntfs-3g", "fswatch"] {
                XCTAssertTrue(cli.contains(dependency), dependency)
            }
            for script in [gui, cli] {
                // Syntax check only; never install anything on the test Mac.
                let check = Process()
                check.executableURL = URL(fileURLWithPath: "/bin/bash")
                check.arguments = ["-n", "-c", script]
                try check.run()
                check.waitUntilExit()
                XCTAssertEqual(check.terminationStatus, 0, language.rawValue)
            }
        }
    }

    func testGeneratedScriptInstallsCLTAndBrew() {
        let script = Installer.dependencyScript(language: .en)
        XCTAssertTrue(script.contains("xcode-select --install"))
        XCTAssertTrue(script.contains("NONINTERACTIVE=1"))
        XCTAssertTrue(script.contains("https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh"))
        XCTAssertTrue(script.contains("https://gitee.com/ineo6/homebrew-install/raw/master/install.sh"))
        XCTAssertTrue(script.contains("macfuse"))
        XCTAssertTrue(script.contains("ntfs-3g"))
        XCTAssertFalse(script.contains("spctl --master-disable"))
        XCTAssertFalse(script.contains("cannot install them"))
        XCTAssertFalse(script.contains("This script cannot install"))
    }
}
