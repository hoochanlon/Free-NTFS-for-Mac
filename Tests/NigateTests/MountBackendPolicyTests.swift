import XCTest
@testable import Nigate
import NigateFSKitCore

final class MountBackendPolicyTests: XCTestCase {
    @MainActor
    func testSavedFSKitSurvivesColdStartBeforeFirstProbe() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let previousState = MountBackendPolicy.controlPlaneState
        let previousLanguage = L10n.language
        defer {
            MountBackendPolicy.updateControlPlaneState(previousState)
            L10n.apply(previousLanguage)
            try? FileManager.default.removeItem(at: url)
        }

        try Data(#"{"mountBackend":"fsKit"}"#.utf8).write(to: url)
        MountBackendPolicy.updateControlPlaneState(.unavailable)
        let model = AppModel(settings: SettingsStore.load(from: url)) { SettingsStore.save($0, to: url) }
        XCTAssertEqual(model.settings.mountBackend, .fsKit)

        // 首次探测前保存其他偏好，也不能把 FSKit 改回兼容后端。
        model.settings.confirmEject.toggle()
        model.persist()
        let reloaded = SettingsStore.load(from: url)
        XCTAssertEqual(reloaded.confirmEject, model.settings.confirmEject)
        XCTAssertEqual(reloaded.mountBackend, .fsKit)

        // 探测确认缺少授权后仍保留已有选择，允许手动切回，但禁止重新选择 FSKit。
        let denied = FSKitControlPlaneService.evaluate(
            client: nil, plugin: nil, bundledExtension: URL(fileURLWithPath: "/Mock.app/Contents/Extensions/NigateFSKitExtension.appex")
        ) { _ in false }
        MountBackendPolicy.updateControlPlaneState(denied)
        XCTAssertFalse(MountBackendPolicy.canUseFSKit())
        model.selectMountBackend(.fsKit)
        XCTAssertEqual(model.settings.mountBackend, .fsKit)
        model.selectMountBackend(.ntfs3gCompatibility)
        XCTAssertEqual(SettingsStore.load(from: url).mountBackend, .ntfs3gCompatibility)
        model.selectMountBackend(.fsKit)
        XCTAssertEqual(model.settings.mountBackend, .ntfs3gCompatibility)
        XCTAssertEqual(SettingsStore.load(from: url).mountBackend, .ntfs3gCompatibility)
    }

    func testMissingOrUnknownBackendDefaultsToCompatibility() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        for json in ["{}", #"{"mountBackend":"unknown"}"#] {
            try Data(json.utf8).write(to: url)
            XCTAssertEqual(SettingsStore.load(from: url).mountBackend, .ntfs3gCompatibility)
        }
    }

    func testFSKitFailsClosedBelowSupportedSystemVersion() {
        XCTAssertThrowsError(try MountBackendPolicy.validate(
            .fsKit,
            systemVersion: NigateSystemVersion(major: 15, minor: 3, patch: 0),
            isFSKitControlPlaneAvailable: true
        )) { error in
            XCTAssertEqual(error as? MountBackendPolicyError, .fsKitRequiresMacOS15_4)
        }
    }

    func testFSKitDoesNotFallbackWhenControlPlaneIsUnavailable() {
        XCTAssertThrowsError(try MountBackendPolicy.validate(
            .fsKit,
            systemVersion: NigateSystemVersion(major: 15, minor: 4, patch: 0),
            isFSKitControlPlaneAvailable: false
        )) { error in
            XCTAssertEqual(error as? MountBackendPolicyError, .fsKitControlPlaneUnavailable)
        }
    }

    func testCompatibilityBackendIsExplicitlyAllowed() throws {
        XCTAssertNoThrow(try MountBackendPolicy.validate(
            .ntfs3gCompatibility,
            systemVersion: NigateSystemVersion(major: 14, minor: 0, patch: 0),
            isFSKitControlPlaneAvailable: false
        ))
    }

    func testSanitizeRepairsFSKitWhenControlPlaneUnavailable() {
        XCTAssertEqual(
            MountBackendPolicy.sanitize(
                .fsKit,
                systemVersion: NigateSystemVersion(major: 15, minor: 4, patch: 0),
                isFSKitControlPlaneAvailable: false
            ),
            .ntfs3gCompatibility
        )
        XCTAssertEqual(
            MountBackendPolicy.sanitize(
                .fsKit,
                systemVersion: NigateSystemVersion(major: 15, minor: 4, patch: 0),
                isFSKitControlPlaneAvailable: true
            ),
            .fsKit
        )
        XCTAssertEqual(
            MountBackendPolicy.sanitize(
                .ntfs3gCompatibility,
                systemVersion: NigateSystemVersion(major: 15, minor: 4, patch: 0),
                isFSKitControlPlaneAvailable: false
            ),
            .ntfs3gCompatibility
        )
        XCTAssertFalse(MountBackendPolicy.canUseFSKit(
            systemVersion: NigateSystemVersion(major: 15, minor: 4, patch: 0),
            isFSKitControlPlaneAvailable: false
        ))
    }
}
