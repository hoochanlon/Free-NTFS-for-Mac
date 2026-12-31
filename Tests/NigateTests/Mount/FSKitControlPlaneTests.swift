import Security
import XCTest
@testable import Nigate
import NigateFSKitCore

final class FSKitControlPlaneTests: XCTestCase {
    private typealias Probe = FSKitControlPlaneService
    private let identifier = NigateFSKit.moduleIdentifier
    private let url = URL(fileURLWithPath: "/Mock App.app/Contents/Extensions/NigateFSKitExtension.appex")

    private func signingInfo(_ entitlements: [String: Any]) -> [String: Any] {
        [
            kSecCodeInfoIdentifier as String: identifier,
            kSecCodeInfoPList as String: [
                "CFBundleIdentifier": identifier,
                "EXAppExtensionAttributes": [
                    "EXExtensionPointIdentifier": "com.apple.fskit.fsmodule",
                    "FSShortName": NigateFSKit.shortName
                ]
            ] as [String: Any],
            kSecCodeInfoEntitlementsDict as String: entitlements
        ]
    }

    func testBuildWithoutExtensionIgnoresSystemRegistration() async {
        let state = await Probe.probe(
            version: NigateSystemVersion(major: 15, minor: 4, patch: 0), extensionExcluded: true
        )
        XCTAssertEqual(state.diagnostic, .extensionNotBundled)
        XCTAssertTrue(state.systemSupported)
        XCTAssertEqual(state.source, .none)
        XCTAssertFalse(state.extensionInstalled)
        XCTAssertFalse(state.extensionEnabled)
        XCTAssertNil(state.hasModuleEntitlement)
        XCTAssertFalse(state.isControlPlaneAvailable)
    }

    func testUnsupportedSystemTakesPriorityOverExcludedExtension() async {
        let version = NigateSystemVersion(major: 15, minor: 3, patch: 0)
        let state = await Probe.probe(version: version, extensionExcluded: true)
        XCTAssertEqual(state, .unsupportedSystem(version))
    }

    func testEnabledRegistrationWithOnlySandboxIsNotReady() throws {
        let line = "+    \(identifier)(5.0.1)\tUUID\tdate\t\(url.path)\n (1 plug-in)"
        let plugin = try XCTUnwrap(PluginKitProbe.parse(line, moduleIdentifier: identifier))
        let state = Probe.evaluate(client: nil, plugin: plugin) { target in
            XCTAssertEqual(target.path, url.path)
            return Probe.signedModuleEntitlement(in: signingInfo(["com.apple.security.app-sandbox": true]))
        }
        XCTAssertTrue(state.extensionInstalled && state.extensionEnabled)
        XCTAssertEqual(state.hasModuleEntitlement, false)
        XCTAssertEqual(state.diagnostic, .moduleEntitlementMissing)
        XCTAssertFalse(state.isControlPlaneAvailable)
        XCTAssertNil(PluginKitProbe.parse("+ \(identifier)Other(1)\t\(url.path)", moduleIdentifier: identifier))
    }

    func testOnlyBooleanModuleEntitlementOnMatchingIdentityCounts() {
        let key = "com.apple.developer.fskit.fsmodule"
        XCTAssertFalse(Probe.signedModuleEntitlement(in: signingInfo(["com.apple.developer.fskit.mount": true])) == true)
        XCTAssertEqual(Probe.signedModuleEntitlement(in: signingInfo([key: false])), false)
        XCTAssertNil(Probe.signedModuleEntitlement(in: signingInfo([key: 1])))
        XCTAssertNil(Probe.signedModuleEntitlement(in: signingInfo([key: "true"])))
        var info = signingInfo([key: true])
        XCTAssertEqual(Probe.signedModuleEntitlement(in: info), true)
        info[kSecCodeInfoIdentifier as String] = "other.extension"
        XCTAssertNil(Probe.signedModuleEntitlement(in: info))
        info = signingInfo([key: true])
        info[kSecCodeInfoPList as String] = ["CFBundleIdentifier": "other.extension"]
        XCTAssertNil(Probe.signedModuleEntitlement(in: info))
    }

    func testUnregisteredBundleOnlyExplainsConfirmedMissingEntitlement() {
        for entitlement: Bool? in [false, true, nil] {
            let state = Probe.evaluate(client: nil, plugin: nil, bundledExtension: url) { target in
                XCTAssertEqual(target, url)
                return entitlement
            }
            XCTAssertFalse(state.extensionInstalled)
            XCTAssertFalse(state.extensionEnabled)
            XCTAssertFalse(state.isControlPlaneAvailable)
            XCTAssertEqual(state.diagnostic, entitlement == false ? .moduleEntitlementMissing : .extensionNotRegistered)
            XCTAssertEqual(state.hasModuleEntitlement, entitlement == false ? false : nil)
        }
    }

    func testRegisteredExtensionTakesPrecedenceOverBundledCopy() {
        let registered = URL(fileURLWithPath: "/Other.app/Contents/Extensions/NigateFSKitExtension.appex")
        let plugin = PluginKitMatch(election: .use, url: registered)
        let state = Probe.evaluate(client: nil, plugin: plugin, bundledExtension: url) { target in
            XCTAssertEqual(target, registered)
            return nil
        }
        XCTAssertEqual(state.diagnostic, .moduleSignatureUnverified)
        XCTAssertFalse(state.isControlPlaneAvailable)
    }

    func testAmbiguousMissingAndConflictingPathsNeverBorrowAuthorization() {
        let plugin = PluginKitMatch(election: .use, url: url)
        let other = URL(fileURLWithPath: "/Other.app/Contents/Extensions/Module.appex")
        let matches: [(FSClientMatch?, PluginKitMatch)] = [
            (nil, PluginKitMatch(election: .use, url: nil)),
            (FSClientMatch(isEnabled: true, url: other), plugin),
            (FSClientMatch(isEnabled: true, url: nil, ambiguous: true), plugin),
            (nil, PluginKitMatch(election: .unknown, url: url))
        ]
        for (client, registration) in matches {
            let state = Probe.evaluate(client: client, plugin: registration) { _ in
                XCTFail("No unique target to validate")
                return true
            }
            XCTAssertFalse(state.isControlPlaneAvailable)
            XCTAssertEqual(state.diagnostic, .moduleSignatureUnverified)
        }
    }

    func testAuthorizationIsRequiredButCannotEnableADisabledModule() {
        let plugin = PluginKitMatch(election: .use, url: url)
        let client = FSClientMatch(isEnabled: true, url: url)
        let ready = Probe.evaluate(client: client, plugin: plugin) { _ in true }
        XCTAssertTrue(ready.isControlPlaneAvailable)
        XCTAssertNil(ready.diagnostic)
        let unknown = Probe.evaluate(client: client, plugin: nil) { _ in nil }
        XCTAssertFalse(unknown.isControlPlaneAvailable)
        XCTAssertEqual(unknown.diagnostic, .moduleSignatureUnverified)
        let disabled = Probe.evaluate(client: client, plugin: .init(election: .ignore, url: url)) { _ in true }
        XCTAssertFalse(disabled.isControlPlaneAvailable)
        XCTAssertEqual(disabled.diagnostic, .extensionDisabled)
        let disabledAndUnsigned = Probe.evaluate(client: client, plugin: .init(election: .ignore, url: url)) { _ in false }
        XCTAssertFalse(disabledAndUnsigned.isControlPlaneAvailable)
        XCTAssertEqual(disabledAndUnsigned.diagnostic, .moduleEntitlementMissing)
        XCTAssertFalse(NigateFSKitControlPlaneState(
            systemSupported: true, extensionInstalled: true, extensionEnabled: true
        ).isControlPlaneAvailable)
    }

    // 故意不满足设备路径校验；任何操作都不能到达 diskutil 或 sudo。
    private var device: NTFSDevice {
        NTFSDevice(disk: "mock", devicePath: "invalid", volume: "mock", volumeName: "mock", volumeUuid: nil,
                   isReadOnly: true, options: "", isMounted: true, isUnmounted: false, canFormat: false, capacity: nil)
    }

    @MainActor
    func testSignatureDiagnosticsAreLocalized() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            let missing = L10n.fsKitDiagnosticText(.moduleEntitlementMissing)
            let unknown = L10n.fsKitDiagnosticText(.moduleSignatureUnverified)
            XCTAssertTrue(missing.contains(Probe.moduleEntitlement), language.rawValue)
            XCTAssertTrue(unknown.contains("FSKit"), language.rawValue)
            XCTAssertNotEqual(missing, unknown)
        }
    }

    @MainActor
    func testMountAndPreUnmountGateRejectStaleSuccessBeforeExecution() async throws {
        let previous = MountBackendPolicy.controlPlaneState
        let previousLanguage = L10n.language
        defer {
            MountBackendPolicy.updateControlPlaneState(previous)
            L10n.apply(previousLanguage)
        }
        L10n.apply(.zhCN)
        let plugin = PluginKitMatch(election: .use, url: url)
        let ready = Probe.evaluate(client: nil, plugin: plugin) { _ in true }
        let denied = Probe.evaluate(client: nil, plugin: plugin) { _ in false }
        var probes = 0
        let service = MountService(backend: .fsKit, executionChanged: { _ in XCTFail("Must not start unmount") },
                                   probeFSKit: { probes += 1; return denied }, askPassword: { _, _ in
            XCTFail("Must not ask for a password")
            throw AppError.cancelled
        })
        for click in [true, false] {
            MountBackendPolicy.updateControlPlaneState(ready)
            do {
                if click { _ = try await service.mount(device) }
                else { try await service.beginMountExecution() }
                XCTFail("Missing module entitlement")
            } catch AppError.userMessage(let message) {
                XCTAssertEqual(message, L10n.fsKitDiagnosticText(.moduleEntitlementMissing))
                XCTAssertTrue(message.contains(Probe.moduleEntitlement))
            }
            XCTAssertEqual(service.backend, .fsKit)
        }
        XCTAssertEqual(probes, 2)
    }

    @MainActor
    func testCompatibilityUnmountAndEjectReachDeviceValidationWithoutFSKit() async throws {
        for backend in [NigateMountBackend.fsKit, .ntfs3gCompatibility] {
            let service = MountService(backend: backend, probeFSKit: {
                XCTFail("Unexpected FSKit check")
                return .unavailable
            }, askPassword: { _, _ in throw AppError.cancelled })
            do { _ = try await service.unmount(device); XCTFail() } catch AppError.invalidPath {}
            do { _ = try await service.eject(device); XCTFail() } catch AppError.invalidPath {}
            if backend == .ntfs3gCompatibility {
                do { _ = try await service.mount(device); XCTFail() } catch AppError.invalidPath {}
            }
        }
    }
}
