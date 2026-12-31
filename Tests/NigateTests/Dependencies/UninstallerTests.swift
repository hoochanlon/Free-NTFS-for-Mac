import XCTest
@testable import Nigate

final class UninstallerTests: XCTestCase {
    // No live commands, filesystem probes, downloads or prompts, even on the affirmative path.
    private final class Fixture {
        let brew = "/opt/homebrew/bin/brew"
        let clt = "/Library/Developer/CommandLineTools"
        let fuse = "/Library/Filesystems/macfuse.fs"
        var files: Set<String> = ["/opt/homebrew/bin/brew", "/Library/Developer/CommandLineTools"]
        var drivers = ["apfs", "ntfs"]
        var responses: [String] = []
        var prompts: [String] = []
        var actions: [[String]] = []
        var downloads = 0
        var failOn: String?
        var mountAfterList = false

        func run(_ flags: [String] = []) throws {
            let options = try XCTUnwrap(UninstallOptions(arguments: ["Nigate", "--uninstall-deps"] + flags))
            let uninstaller = Uninstaller(
                language: .en, exists: { self.files.contains($0) }, drivers: { self.drivers },
                answer: { prompt in
                    self.prompts.append(prompt)
                    return self.responses.isEmpty ? nil : self.responses.removeFirst()
                }, loadHomebrewScript: {
                    self.downloads += 1
                    return "stub"
                }, command: { path, args, capture in
                    if capture {
                        XCTAssertEqual(path, self.brew)
                        switch args {
                        case ["--prefix"]: return "/opt/homebrew\n"
                        case ["list", "--formula", "-1"]: return "ntfs-3g-mac\nntfs-3g\nntfs-3g-extra\nfswatch\ngit\n"
                        case ["list", "--cask", "-1"]:
                            if self.mountAfterList { self.drivers.append("macfuse") }
                            return "macfuse\nother\n"
                        default: XCTFail("Unexpected query: \(args)"); return ""
                        }
                    }
                    self.actions.append([path] + args)
                    if args.last == self.failOn { throw AppError.failed("in use") }
                    return ""
                }
            )
            try uninstaller.run(options)
        }

        var removeHomebrew: [String] { ["/bin/bash", "-c", "stub", "uninstall.sh", "--path=/opt/homebrew", "--force"] }
        var removeCLT: [String] { ["/usr/bin/sudo", "/bin/rm", "-rf", clt] }
    }

    func testDefaultOnlyRemovesNamedDependenciesWithoutConfirmation() throws {
        let f = Fixture()
        try f.run()
        XCTAssertEqual(f.actions, [
            [f.brew, "uninstall", "--formula", "ntfs-3g-mac"],
            [f.brew, "uninstall", "--formula", "ntfs-3g"],
            [f.brew, "uninstall", "--formula", "fswatch"],
            [f.brew, "uninstall", "--cask", "macfuse"]
        ])
        XCTAssertTrue(f.prompts.isEmpty)
        XCTAssertEqual(f.downloads, 0)
    }

    func testConfirmationIsIndependentAndDefaultsToKeep() throws {
        for (input, brew, clt) in [(["Y", "n"], true, false), (["n", "yes"], false, true),
                                   (["y", "y"], true, true), (["", ""], false, false),
                                   (["maybe", "yesterday"], false, false), ([], false, false)] {
            let f = Fixture()
            f.responses = input
            try f.run(["--with-clt", "--with-homebrew"])
            XCTAssertEqual(f.prompts.map { $0.components(separatedBy: ":")[0] }, ["/opt/homebrew", f.clt])
            XCTAssertEqual(f.downloads, brew ? 1 : 0)
            XCTAssertEqual(f.actions.contains(f.removeHomebrew), brew)
            XCTAssertEqual(f.actions.contains(f.removeCLT), clt)
            if brew && clt { XCTAssertEqual(Array(f.actions.suffix(2)), [f.removeHomebrew, f.removeCLT]) }
        }
    }

    func testSingleOptionNeverAsksForOrRemovesOtherTool() throws {
        for flag in ["--with-homebrew", "--with-clt"] {
            let f = Fixture()
            f.responses = ["y", "y"]
            try f.run([flag])
            XCTAssertEqual(f.prompts.count, 1)
            XCTAssertEqual(f.actions.filter { $0.first != f.brew }, [flag == "--with-clt" ? f.removeCLT : f.removeHomebrew])
        }
    }

    func testMissingToolsAreSkippedAndStandaloneFuseUsesVendorTool() throws {
        let f = Fixture()
        f.files = []
        try f.run(["--with-homebrew", "--with-clt"])
        XCTAssertTrue(f.actions.isEmpty)
        XCTAssertTrue(f.prompts.isEmpty)
        f.files = [f.fuse]
        XCTAssertThrowsError(try f.run())
        XCTAssertTrue(f.actions.isEmpty)
        let tool = f.fuse + "/Contents/Resources/uninstall_macfuse"
        f.files.insert(tool)
        try f.run()
        XCTAssertEqual(f.actions, [["/usr/bin/sudo", tool]])
    }

    func testActiveVolumesAndNewMountsBlockRemoval() {
        for driver in ["macfuse", "osxfuse", "ntfs-3g", "fusefs", "sshfs-fuse"] {
            let f = Fixture()
            f.drivers.append(driver)
            XCTAssertThrowsError(try f.run(["--with-homebrew", "--with-clt"]))
            XCTAssertTrue(f.actions.isEmpty)
            XCTAssertTrue(f.prompts.isEmpty)
        }
        let f = Fixture()
        f.mountAfterList = true
        XCTAssertThrowsError(try f.run())
        XCTAssertTrue(f.actions.isEmpty)
    }

    func testBrewFailureStopsBeforeRemovingFuseOrSharedTools() {
        let f = Fixture()
        f.failOn = "ntfs-3g-mac"
        f.responses = ["y", "y"]
        XCTAssertThrowsError(try f.run(["--with-homebrew", "--with-clt"]))
        XCTAssertEqual(f.actions, [[f.brew, "uninstall", "--formula", "ntfs-3g-mac"]])
        XCTAssertTrue(f.prompts.isEmpty)
        XCTAssertEqual(f.downloads, 0)
    }
}
