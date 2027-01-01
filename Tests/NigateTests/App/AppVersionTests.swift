import AppKit
import XCTest
@testable import Nigate

final class AppVersionTests: XCTestCase {
    func testBundleVersionWinsOverSourcePlist() throws {
        let plist = try appPlist()
        XCTAssertEqual(AppVersion.resolve(bundleVersion: "9.9.9", sourcePlist: plist), "9.9.9")
    }

    func testValidBundleVersionDoesNotLocateSourcePlist() {
        var sourceLookupCount = 0
        func locateSourcePlist() -> URL? {
            sourceLookupCount += 1
            return nil
        }

        XCTAssertEqual(
            AppVersion.resolve(bundleVersion: " 9.9.9\n", sourcePlist: locateSourcePlist()),
            "9.9.9"
        )
        XCTAssertEqual(sourceLookupCount, 0, "包内版本有效时，不应访问构建机的源码目录")
    }

    func testMissingBundleVersionLocatesSourcePlistOnce() throws {
        let plist = try appPlist()
        let expected = try XCTUnwrap(AppVersion.shortVersion(in: plist))
        var sourceLookupCount = 0
        func locateSourcePlist() -> URL? {
            sourceLookupCount += 1
            return plist
        }

        XCTAssertEqual(
            AppVersion.resolve(bundleVersion: nil, sourcePlist: locateSourcePlist()),
            expected
        )
        XCTAssertEqual(sourceLookupCount, 1)
    }

    func testUnexpandedBuildSettingFallsBackToSourcePlist() throws {
        let plist = try appPlist()
        let expected = try XCTUnwrap(AppVersion.shortVersion(in: plist))
        XCTAssertEqual(
            AppVersion.resolve(bundleVersion: "$(MARKETING_VERSION)", sourcePlist: plist),
            expected
        )
        XCTAssertEqual(AppVersion.resolve(bundleVersion: "  ", sourcePlist: plist), expected)
    }

    func testSourceWalkFindsAppPlistNotExtensionPlist() throws {
        let source = try TestPaths.macOS.appendingPathComponent("Sources/Nigate/Domain/AppVersion.swift")
        let found = try XCTUnwrap(AppVersion.sourceInfoPlistURL(startingAt: source.path))
        XCTAssertEqual(found.standardizedFileURL, try appPlist().standardizedFileURL)
    }

    func testMissingVersionIsZero() {
        XCTAssertEqual(AppVersion.resolve(bundleVersion: nil, sourcePlist: nil), "0")
        XCTAssertNil(AppVersion.concrete("$(CURRENT_PROJECT_VERSION)"))
    }

    func testAppImagesAreAvailableInResourceSubdirectories() throws {
        let images = [
            "AppIcons/AppIcon.icns", "AppIcons/AppIcon-white.icns",
            "AppIcons/nigate.svg", "AppIcons/nigate-lite.svg",
            "About/avatar.svg", "About/hoochanlon.svg",
            "About/blog.svg", "About/email.svg", "About/github.svg",
            "Icons/bilibili.svg", "Icons/cyber-eye.svg", "Icons/lab.svg", "Icons/list-check.svg",
            "Icons/lite.svg", "Icons/paperclip.svg", "Icons/pin.svg", "Icons/sync.svg",
            "Icons/youtube-1.svg", "Icons/bbc-news.svg", "Icons/zhihu.svg", "Icons/wikipedia.svg",
            "Badges/hwuchenglung.svg", "Badges/madeinchina-1.svg", "Badges/madeinchina-2.svg",
            "Badges/madeintaiwan-1.svg", "Badges/madeintaiwan-2.svg",
            "Badges/madewithlove-1.svg", "Badges/madewithlove-2.svg", "Badges/madewithlove-3.svg",
            "Badges/mit-license.svg",
            "Support/pay.svg", "Support/telegram.svg", "Support/telegram.png", "Support/Sponsor Code.png"
        ]
        for path in images {
            let url = try XCTUnwrap(L10n.resource(path), path)
            XCTAssertTrue(url.path.hasSuffix("/" + path), url.path)
        }
    }

    func testPreviewSyncIconDecodesInAppKit() throws {
        let url = try XCTUnwrap(L10n.resource("Icons/sync.svg"))
        let image = try XCTUnwrap(NSImage(contentsOf: url))
        XCTAssertTrue(image.isValid)
        XCTAssertGreaterThan(image.size.width, 0)
        XCTAssertGreaterThan(image.size.height, 0)
    }

    func testExperimentalBadgeIconDecodesInAppKit() throws {
        let url = try XCTUnwrap(L10n.resource("Icons/lab.svg"))
        let image = try XCTUnwrap(NSImage(contentsOf: url))
        XCTAssertTrue(image.isValid)
    }

    func testUsageDescriptionsCoverBundleLocalizations() throws {
        let plist = try appPlist()
        let data = try Data(contentsOf: plist)
        let object = try XCTUnwrap(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let locales = try XCTUnwrap(object["CFBundleLocalizations"] as? [String])
        XCTAssertEqual(object["CFBundleDevelopmentRegion"] as? String, "en")
        XCTAssertTrue(locales.contains("en"))

        let keys = ["NSAppleEventsUsageDescription", "NSRemovableVolumesUsageDescription"]
        for locale in locales {
            let url = plist.deletingLastPathComponent()
                .appendingPathComponent("Resources/\(locale).lproj/InfoPlist.strings")
            let stringsData = try Data(contentsOf: url)
            let strings = try XCTUnwrap(
                try PropertyListSerialization.propertyList(from: stringsData, format: nil) as? [String: String],
                url.path
            )
            for key in keys {
                let value = try XCTUnwrap(strings[key], "\(locale): \(key)")
                XCTAssertFalse(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(locale): \(key)")
                if locale == "en" {
                    XCTAssertEqual(value, object[key] as? String, key)
                }
            }
        }
    }

    private func appPlist() throws -> URL {
        let plist = try TestPaths.macOS.appendingPathComponent("Info.plist")
        XCTAssertTrue(FileManager.default.fileExists(atPath: plist.path))
        return plist
    }
}
