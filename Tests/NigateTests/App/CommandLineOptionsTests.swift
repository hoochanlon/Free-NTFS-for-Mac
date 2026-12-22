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
        for (short, long) in [("-d", "--devices"), ("-s", "--settings"), ("-h", "--help"), ("-v", "--version")] {
            XCTAssertTrue(help.out.contains("nigate \(long), \(short)"), short)
            let actual = try launcher.run([short])
            let expected = try launcher.run([long])
            XCTAssertEqual(actual.status, 0, short)
            XCTAssertEqual(actual.out, expected.out, short)
            XCTAssertEqual(actual.err, "", short)
        }
        for arguments in [["-x"], ["-ds"], ["-d", "-s"], ["-h", "extra"]] {
            let result = try launcher.run(arguments)
            XCTAssertEqual(result.status, 64)
            XCTAssertEqual(result.out, "")
            XCTAssertEqual(result.err, help.out)
        }
    }

    func testHelpAndVersionOnlyWriteToTerminal() throws {
        let launcher = try makeLauncher()
        let help = try launcher.run(["--help"])
        XCTAssertEqual(help.status, 0)
        XCTAssertEqual(help.err, "")
        XCTAssertEqual(help.out.split(separator: "\n").count, 5)
        for command in ["nigate ", "nigate --devices", "nigate --settings", "nigate --help", "nigate --version"] {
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
        for address in ["https://devices", "nigate://unknown", "nigate://settings/", "nigate://devices?",
                        "nigate://devices?tab=settings", "nigate://settings#extra", "nigate://user@devices"] {
            let url = try XCTUnwrap(URL(string: address))
            XCTAssertNil(CommandLineRoute.tab(for: url), address)
        }
    }
}
