import Foundation
import XCTest
@testable import Nigate

final class CommandLineOptionsTests: XCTestCase {
    func testSwiftRunLiteOptionIsCaseInsensitiveAndRequiresGuideResources() {
        XCTAssertTrue(NigateLaunchOptions.includesGuide(
            arguments: ["/tmp/Nigate", "--devices"], guideResourceAvailable: true
        ))
        XCTAssertFalse(NigateLaunchOptions.includesGuide(
            arguments: ["/tmp/Nigate", "--lite"], guideResourceAvailable: true
        ))
        XCTAssertFalse(NigateLaunchOptions.includesGuide(
            arguments: ["/tmp/Nigate", "--LITE"], guideResourceAvailable: true
        ))
        XCTAssertFalse(NigateLaunchOptions.includesGuide(
            arguments: ["/tmp/Nigate", "--lite"], guideResourceAvailable: false
        ))
    }

    func testDependencyInstallRequiresAnExplicitStandaloneFlag() {
        XCTAssertTrue(NigateLaunchOptions.installsDependencies(arguments: ["Nigate", "--install-deps"]))
        for arguments in [["Nigate"], ["Nigate", "--install-deps", "--fresh"], ["Nigate", "--install-deps=true"],
                          ["Nigate", "nigate://install-deps"], ["--install-deps"]] {
            XCTAssertFalse(NigateLaunchOptions.installsDependencies(arguments: arguments))
        }
    }

    func testSwiftPMCommandsAndEditionFlags() {
        for (flag, expected) in [("-d", SwiftPMCommand.open(.devices)), ("--devices", .open(.devices)),
                                 ("-s", .open(.settings)), ("--settings", .open(.settings)),
                                 ("-h", .help), ("--help", .help), ("-v", .version), ("--version", .version)] {
            XCTAssertEqual(SwiftPMCommand(arguments: ["nigate", flag]), expected)
            XCTAssertEqual(SwiftPMCommand(arguments: ["nigate", "--LITE", flag, "--fresh"]), expected)
        }
        XCTAssertEqual(SwiftPMCommand(arguments: ["nigate", "--lite", "--fresh"]), .open(nil))
        XCTAssertEqual(SwiftPMCommand(arguments: ["nigate", "-d"]).tab, .devices)
        XCTAssertEqual(SwiftPMCommand(arguments: ["nigate", "--settings"]).tab, .settings)
    }

    #if DEBUG
    func testAlertPreviewOnlyAcceptsStandaloneDebugCommand() {
        XCTAssertEqual(SwiftPMCommand(arguments: ["nigate", "--preview-alerts"]), .previewAlerts)
        for flag in ["--devices", "--fresh", "--lite", "--install-deps", "--uninstall-deps"] {
            XCTAssertEqual(SwiftPMCommand(arguments: ["nigate", flag, "--preview-alerts"]), .invalid)
            XCTAssertEqual(SwiftPMCommand(arguments: ["nigate", "--preview-alerts", flag]), .invalid)
        }
    }
    #endif

    func testSwiftPMDependencyCommandsAreExplicitAndCannotTargetTheInstalledApp() {
        for flag in ["-i", "--install-deps"] {
            XCTAssertEqual(SwiftPMCommand(arguments: ["nigate", flag]), .installDependencies)
        }
        for flag in ["-u", "--uninstall-deps"] {
            XCTAssertEqual(SwiftPMCommand(arguments: ["nigate", flag]), .uninstallDependencies(UninstallOptions()))
            let command = SwiftPMCommand(arguments: ["nigate", flag, "--with-clt", "--with-homebrew"])
            guard case .uninstallDependencies(let options) = command else { return XCTFail(flag) }
            XCTAssertTrue(options.clt && options.homebrew)
        }
        for flags in [["--uninstall-cli"], ["--uninstall"], ["--fresh", "-i"], ["--install-deps", "--lite"],
                      ["-u", "--fresh"], ["-u", "--with-clt", "--with-clt"], ["--uninstall-deps", "--uninstall"],
                      ["-d", "-s"], ["nigate://install-deps"], ["--unknown"]] {
            XCTAssertEqual(SwiftPMCommand(arguments: ["nigate"] + flags), .invalid, flags.description)
        }
    }

    func testSwiftRunFreshIsIndependentOfEdition() {
        for (args, full) in [(["nigate", "--fresh"], true),
                             (["nigate", "--lite", "--fresh"], false),
                             (["nigate", "--FRESH", "--lite"], false)] {
            XCTAssertTrue(NigateLaunchOptions.usesFreshProfile(arguments: args))
            XCTAssertEqual(NigateLaunchOptions.includesGuide(arguments: args, guideResourceAvailable: true), full)
            XCTAssertFalse(NigateLaunchOptions.includesGuide(arguments: args, guideResourceAvailable: false))
        }
        for args in [["nigate"], ["nigate", "--lite"], ["--fresh"], ["nigate", "--fresh=false"]] {
            XCTAssertFalse(NigateLaunchOptions.usesFreshProfile(arguments: args))
        }
    }

    // Exercise the installed layout and the symlink, without launching an app on the test Mac.
    private struct Launcher {
        let directory: URL
        let app: URL
        let command: URL

        init() throws {
            let fm = FileManager.default
            directory = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
            app = directory.appendingPathComponent("Nigate Test.app")
            command = directory.appendingPathComponent("nigate")
            let executable = app.appendingPathComponent("Contents/Resources/bin/nigate")
            let source = try TestPaths.macOS.appendingPathComponent("Scripts/nigate.sh")
            let script = try String(contentsOf: source, encoding: .utf8)
            // Print each argument on its own line so a broken quote is visible in the assertion.
            let stubbed = script.replacingOccurrences(of: "/usr/bin/open", with: "/usr/bin/printf '%s\\n'")
            try fm.createDirectory(at: executable.deletingLastPathComponent(), withIntermediateDirectories: true)
            try stubbed.write(to: executable, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
            let binary = app.appendingPathComponent("Contents/MacOS/Nigate")
            try fm.createDirectory(at: binary.deletingLastPathComponent(), withIntermediateDirectories: true)
            // Stub the bundled binary too: this must never invoke a real dependency installer.
            let stub = "#!/bin/sh\n/usr/bin/printf '%s\\n' \"$@\"\n"
            try stub.write(to: binary, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)
            try fm.createSymbolicLink(at: command, withDestinationURL: executable)
            let plist = try PropertyListSerialization.data(
                fromPropertyList: ["CFBundleShortVersionString": "9.8.7"], format: .binary, options: 0
            )
            try plist.write(to: app.appendingPathComponent("Contents/Info.plist"))
        }

        func run(_ arguments: [String], language: String = "C") throws -> (status: Int32, out: String, err: String) {
            let process = Process()
            let stdout = Pipe(), stderr = Pipe()
            process.executableURL = command
            process.arguments = arguments
            process.environment = ["LANG": language, "PATH": "/usr/bin:/bin"]
            process.standardOutput = stdout
            process.standardError = stderr
            try process.run()
            process.waitUntilExit()
            return (process.terminationStatus,
                    String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self),
                    String(decoding: stderr.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self))
        }
    }

    private func makeLauncher() throws -> Launcher {
        let launcher = try Launcher()
        addTeardownBlock { [directory = launcher.directory] in try FileManager.default.removeItem(at: directory) }
        return launcher
    }

    func testOpenTargetsBundledAppAndRoutesToRequestedTab() throws {
        let launcher = try makeLauncher()
        // readlink -f resolves /var to /private/var, unlike Foundation's temporaryDirectory.
        let appPath = try XCTUnwrap(realpath(launcher.app.path, nil))
        defer { free(appPath) }
        let openApp = "-a\n\(String(cString: appPath))\n"
        let main = try launcher.run([])
        XCTAssertEqual(main.status, 0)
        XCTAssertEqual(main.out, openApp)
        XCTAssertEqual(main.err, "")
        for (option, tab) in [("--devices", AppTab.devices), ("--settings", AppTab.settings)] {
            let result = try launcher.run([option])
            XCTAssertEqual(result.status, 0)
            XCTAssertEqual(result.err, "")
            XCTAssertEqual(result.out, openApp + "nigate://\(option.dropFirst(2))\n")
            let address = try XCTUnwrap(result.out.split(separator: "\n").last)
            let url = try XCTUnwrap(URL(string: String(address)))
            XCTAssertEqual(CommandLineRoute.tab(for: url), tab)
        }
    }

    func testShortOptionsMatchLongOptionsAndAppearInHelp() throws {
        let launcher = try makeLauncher()
        let help = try launcher.run(["-h"])
        for (short, long) in [("-d", "--devices"), ("-s", "--settings"), ("-i", "--install-deps"),
                              ("-u", "--uninstall-deps"), ("-h", "--help"), ("-v", "--version")] {
            XCTAssertTrue(help.out.contains("nigate \(long), \(short)"), short)
            let actual = try launcher.run([short])
            let expected = try launcher.run([long])
            XCTAssertEqual(actual.status, 0, short)
            XCTAssertEqual(actual.out, expected.out, short)
            XCTAssertEqual(actual.err, "", short)
        }
        XCTAssertEqual(try launcher.run(["-i"]).out, "--install-deps\n")
        for arguments in [["-x"], ["-ds"], ["-d", "-s"], ["-h", "extra"], ["-i", "extra"], ["--install-deps", "--devices"]] {
            let result = try launcher.run(arguments)
            XCTAssertEqual(result.status, 64)
            XCTAssertEqual(result.out, "")
            XCTAssertEqual(result.err, help.out)
        }
    }

    func testUninstallPassesOnlyExplicitModifiersToTheBinary() throws {
        let launcher = try makeLauncher()
        for extra in [[], ["--with-homebrew"], ["--with-clt"], ["--with-clt", "--with-homebrew"],
                      ["--with-homebrew", "--with-clt"]] {
            let args = ["--uninstall-deps"] + extra
            let options = try XCTUnwrap(UninstallOptions(arguments: ["Nigate"] + args))
            XCTAssertEqual(options.homebrew, extra.contains("--with-homebrew"))
            XCTAssertEqual(options.clt, extra.contains("--with-clt"))
            for flag in ["-u", "--uninstall-deps"] {
                let result = try launcher.run([flag] + extra)
                XCTAssertEqual(result.status, 0)
                XCTAssertEqual(result.out, args.joined(separator: "\n") + "\n")
                XCTAssertEqual(result.err, "")
            }
        }
        for args in [["--with-clt"], ["--with-homebrew"], ["--devices", "--with-clt"], ["--install-deps", "--with-clt"],
                     ["--uninstall-deps", "--yes"], ["--uninstall-deps", "--with-clt", "--with-clt"],
                     ["--uninstall-deps", "--with-homebrew", "--with-homebrew"], ["--uninstall-deps", "--install-deps"],
                     ["--uninstall-deps", "--with-homebrew", "--with-clt", "extra"], ["nigate://uninstall-deps"]] {
            XCTAssertNil(UninstallOptions(arguments: ["Nigate"] + args))
            let result = try launcher.run(args)
            XCTAssertEqual(result.status, 64)
            XCTAssertTrue(result.out.isEmpty)
        }
        XCTAssertNil(CommandLineRoute.tab(for: try XCTUnwrap(URL(string: "nigate://uninstall-deps"))))
    }

    func testAppAndCLIUninstallAreSeparateTerminalOnlyRequests() throws {
        let launcher = try makeLauncher()
        for (flag, expected) in [("--uninstall-cli", UninstallRequest.cli), ("--uninstall", .application)] {
            XCTAssertEqual(UninstallRequest(arguments: ["Nigate", flag]), expected)
            let result = try launcher.run([flag])
            XCTAssertEqual(result.status, 0)
            XCTAssertEqual(result.out, flag + "\n")
            let url = try XCTUnwrap(URL(string: "nigate://\(flag.dropFirst(2))"))
            XCTAssertNil(CommandLineRoute.tab(for: url))
            for extra in ["--yes", "--with-homebrew", "--with-clt", "--uninstall-deps", "--fresh"] {
                XCTAssertNil(UninstallRequest(arguments: ["Nigate", flag, extra]))
                XCTAssertEqual(try launcher.run([flag, extra]).status, 64)
            }
        }
    }

    func testHelpAndVersionOnlyWriteToTerminal() throws {
        let launcher = try makeLauncher()
        let help = try launcher.run(["--help"])
        XCTAssertEqual(help.status, 0)
        XCTAssertEqual(help.err, "")
        XCTAssertEqual(help.out.split(separator: "\n").count, 11)
        for command in ["nigate --uninstall-cli ", "nigate --uninstall ",
                        "nigate ", "nigate --devices", "nigate --settings", "nigate --install-deps", "nigate --uninstall-deps",
                        "nigate -u --with-homebrew", "nigate -u --with-clt", "nigate --help", "nigate --version"] {
            XCTAssertTrue(help.out.contains(command))
        }
        XCTAssertTrue(help.out.contains("Open the main window"))
        let chinese = try launcher.run(["--help"], language: "zh_CN.UTF-8")
        XCTAssertTrue(chinese.out.contains("打开 NTFS 卷页面"))
        let version = try launcher.run(["--version"])
        XCTAssertEqual(version.status, 0)
        XCTAssertEqual(version.out, "Nigate 9.8.7\n")
        XCTAssertEqual(version.err, "")
    }

    func testInvalidArgumentsShowUsageWithoutOpeningApp() throws {
        let launcher = try makeLauncher()
        for arguments in [["--unknown"], [""], ["--devices", "--settings"], ["--help", "extra"]] {
            let result = try launcher.run(arguments)
            XCTAssertEqual(result.status, 64)
            XCTAssertEqual(result.out, "")
            XCTAssertTrue(result.err.contains("nigate --help"))
        }
    }

    func testBundleRegistersSchemeAndOnlyExactPageURLsAreAccepted() throws {
        let data = try Data(contentsOf: TestPaths.macOS.appendingPathComponent("Info.plist"))
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        let types = try XCTUnwrap(plist?["CFBundleURLTypes"] as? [[String: Any]])
        XCTAssertTrue(types.contains { ($0["CFBundleURLSchemes"] as? [String])?.contains("nigate") == true })
        for address in ["https://devices", "nigate://unknown", "nigate://install-deps", "nigate://settings/", "nigate://devices?",
                        "nigate://devices?tab=settings", "nigate://settings#extra", "nigate://user@devices"] {
            let url = try XCTUnwrap(URL(string: address))
            XCTAssertNil(CommandLineRoute.tab(for: url), address)
        }
    }
}
