import XCTest
import NigateMountIPC
import Security
@testable import Nigate

@MainActor
final class MountAuthorizationTests: XCTestCase {
    private let partition = UUID()
    private let volume = UUID()
    private var device: NTFSDevice {
        NTFSDevice(disk: "disk901s2", devicePath: "/dev/disk901s2", volume: "", volumeName: "Mock",
                   volumeUuid: volume.uuidString, partitionUuid: partition.uuidString, isReadOnly: true,
                   options: "", isMounted: false, isUnmounted: true, canFormat: false, capacity: nil)
    }

    func testPasswordRetentionSettingsMigration() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertEqual(PasswordRetention.available(isFresh: false), [.session, .permanent])
        XCTAssertEqual(PasswordRetention.available(isFresh: true), [.session])
        XCTAssertEqual(SettingsStore.load(from: url).passwordRetention, .session)
        for (raw, remember) in [
            ("{}", true),
            (#"{"savePassword":true}"#, true),
            (#"{"savePassword":false}"#, false),
            (#"{"passwordRetention":"temporary"}"#, true),
            (#"{"passwordRetention":"never"}"#, false),
            (#"{"savePassword":true,"passwordRetention":"unknown"}"#, false)
        ] {
            try Data(raw.utf8).write(to: url)
            let settings = SettingsStore.load(from: url)
            XCTAssertEqual(settings.passwordRetention, .session, raw)
            XCTAssertEqual(settings.rememberPassword, remember, raw)
        }
        for mode in PasswordRetention.allCases {
            for remember in [false, true] {
                let settings = AppSettings(passwordRetention: mode, rememberPassword: remember)
                SettingsStore.save(settings, to: url)
                XCTAssertEqual(SettingsStore.load(from: url, isFresh: false), settings)
                let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
                XCTAssertEqual(json["passwordRetention"] as? String, mode.rawValue)
                XCTAssertEqual(json["rememberPassword"] as? Bool, remember)
                XCTAssertNil(json["savePassword"])
            }
        }
        SettingsStore.save(AppSettings(passwordRetention: .permanent), to: url)
        XCTAssertEqual(SettingsStore.load(from: url, isFresh: true).passwordRetention, .session)
    }

    func testSettingsMigrationAndNoPersistentGrant() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(#"{"savePassword":false}"#.utf8).write(to: url)
        var settings = SettingsStore.load(from: url)
        XCTAssertEqual(settings.authorizationMode, .password)
        XCTAssertTrue(settings.keepAuthorization)
        XCTAssertEqual(settings.passwordRetention, .session)
        XCTAssertFalse(settings.rememberPassword)
        settings.authorizationMode = .system
        settings.keepAuthorization = false
        SettingsStore.save(settings, to: url)
        XCTAssertEqual(SettingsStore.load(from: url), settings)
        let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(Set(saved.keys.filter { $0.lowercased().contains("authoriz") }), ["authorizationMode", "keepAuthorization"])
        try Data(#"{"authorizationMode":"unknown"}"#.utf8).write(to: url)
        XCTAssertEqual(SettingsStore.load(from: url).authorizationMode, .system)
    }

    func testSourceBuildCannotInstallOrSilentlySwitch() async throws {
        switch MountAuthorization.checkInstallation() {
        case .failure(.sourceBuild): break
        default: XCTFail("A source build must not provide an authorization helper")
        }
        var saved = AppSettings(language: L10n.language)
        let model = AppModel(settings: saved) { saved = $0 }
        await model.mountAuthorization.refresh()
        XCTAssertEqual(model.mountAuthorization.status, .unavailable)
        XCTAssertEqual(model.mountAuthorization.installationIssue, .sourceBuild)
        model.selectAuthorization(.system)
        XCTAssertEqual(model.settings.authorizationMode, .password)
        XCTAssertNil(model.windowConfirm)
        XCTAssertThrowsError(try model.mountAuthorization.updateRegistration(install: true))
        let native = AppModel(settings: AppSettings(authorizationMode: .system, language: L10n.language)) { saved = $0 }
        native.dependencies = DependencyStatus(macfuse: true, ntfs3g: false, macosVersion: true, isProbed: true)
        XCTAssertFalse(native.missingMountDependencies)
        let request = MountRequest(operation: .mount, disk: device.disk, partition: partition, volume: nil)
        do {
            try await native.mountAuthorization.perform(request, keep: true) { XCTFail("No helper may run") }
            XCTFail("Unavailable service accepted a request")
        } catch AppError.userMessage(let message) {
            XCTAssertEqual(message, L10n.systemAuthorizationUnavailable)
        }
        XCTAssertFalse(native.mountAuthorization.active)
        XCTAssertEqual(native.settings.authorizationMode, .system)
        do {
            _ = try await native.askPassword("", [:], for: .mount, owner: UUID())
            XCTFail("System authorization must not use a password")
        } catch AppError.userMessage(let message) {
            XCTAssertEqual(message, L10n.systemAuthorizationUnavailable)
        }
        XCTAssertNil(native.passwordSheet)
        native.busyDisks.insert(device.devicePath)
        native.selectAuthorization(.password)
        XCTAssertEqual(native.settings.authorizationMode, .system)
        native.busyDisks.removeAll()
        native.selectAuthorization(.password)
        XCTAssertEqual(saved.authorizationMode, .password)
        XCTAssertTrue(native.missingMountDependencies)
    }

    func testRestrictedOperationsAndBackend() throws {
        let service = MountService(backend: .ntfs3gCompatibility) { _, _ in XCTFail(); throw AppError.cancelled }
        let fsKit = MountService(backend: .fsKit) { _, _ in XCTFail(); throw AppError.cancelled }
        for action: DeviceAction in [.mount, .unmount, .restore] {
            let request = try service.systemRequest(for: action, device: device)
            XCTAssertEqual(request.operation.rawValue, action.rawValue)
            XCTAssertEqual(request.partition, partition)
            XCTAssertEqual(request.volume, volume)
            XCTAssertThrowsError(try fsKit.systemRequest(for: action, device: device))
        }
        for action: DeviceAction in [.repair, .rename, .format, .eject] {
            XCTAssertThrowsError(try service.systemRequest(for: action, device: device))
        }
        var changed = device
        changed.devicePath = "/dev/disk901s1"
        XCTAssertThrowsError(try service.systemRequest(for: .mount, device: changed))
        changed = device
        changed.partitionUuid = "unverified"
        XCTAssertThrowsError(try service.systemRequest(for: .mount, device: changed))
        changed.partitionUuid = nil
        changed.volumeUuid = nil
        XCTAssertThrowsError(try service.systemRequest(for: .mount, device: changed))
    }

    func testOnlyIdentifiedExternalPhysicalPartitionsMatch() {
        let request = MountRequest(operation: .mount, disk: device.disk, partition: partition, volume: volume)
        var info: [String: Any] = ["DeviceIdentifier": device.disk, "DeviceNode": device.devicePath,
            "DiskUUID": partition.uuidString, "VolumeUUID": volume.uuidString, "Internal": false,
            "Whole": false, "VirtualOrPhysical": "Physical"]
        XCTAssertTrue(request.matches(info))
        for key in ["Internal", "Whole", "DeviceNode", "DeviceIdentifier", "DiskUUID", "VirtualOrPhysical"] {
            var incomplete = info
            incomplete[key] = nil
            XCTAssertFalse(request.matches(incomplete))
        }
        info["VolumeUUID"] = UUID().uuidString
        XCTAssertFalse(request.matches(info))
        info["VolumeUUID"] = nil
        XCTAssertTrue(request.matches(info))
        info["Internal"] = true
        XCTAssertFalse(request.matches(info))
        for disk in ["disk1", "disk1s0", "disk2s1s1", "/dev/disk2s1", "disk2s1\n", "../disk2s1"] {
            XCTAssertFalse(MountRequest(operation: .mount, disk: disk, partition: partition, volume: nil).valid)
        }
    }

    func testServiceIdentitiesAndRequirements() throws {
        let app = URL(fileURLWithPath: "/Applications/Nigate.app")
        let team = "AB12345678"
        let full = try XCTUnwrap(MountInstallation(app: app, team: team))
        let lite = try XCTUnwrap(MountInstallation(app: URL(fileURLWithPath: "/Applications/Nigate-Lite.app"), team: team))
        XCTAssertNotEqual(full.service, lite.service)
        XCTAssertNil(MountInstallation(app: app, team: "-"))
        XCTAssertNil(MountInstallation(app: URL(fileURLWithPath: "/tmp/Nigate.app"), team: team))
        for identifier in [MountInstallation.hostID, MountInstallation.helperID, MountInstallation.driverID] {
            var requirement: SecRequirement?
            XCTAssertEqual(SecRequirementCreateWithString(full.requirement(identifier) as CFString, [], &requirement), errSecSuccess)
        }
    }
}
