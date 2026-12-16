import XCTest
@testable import Nigate
import NigateFSKitCore

final class MountBackendPolicyTests: XCTestCase {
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
