import Foundation
import Security

public enum MountRight {
    public static func check(_ ref: AuthorizationRef, interactive: Bool) -> OSStatus {
        "system.privilege.admin".withCString { name in
            var item = AuthorizationItem(name: name, valueLength: 0, value: nil, flags: 0)
            return withUnsafeMutablePointer(to: &item) { pointer in
                var requested = AuthorizationRights(count: 1, items: pointer)
                let flags: AuthorizationFlags = interactive ? [.interactionAllowed, .extendRights] : []
                return AuthorizationCopyRights(ref, &requested, nil, flags, nil)
            }
        }
    }
}

/// No command strings, mount paths, options, uid/gid or environment cross this boundary.
@objc public protocol MountEndpoint {
    func perform(_ request: Data, authorization: Data?, reply: @escaping (Int) -> Void)
}

public enum MountReply: Int, Sendable {
    case success, unauthorized, unsupported, failed
}

public struct MountRequest: Codable, Sendable {
    public enum Operation: String, Codable, Sendable { case mount, unmount, restore }
    public let operation: Operation
    public let disk: String
    public let partition: UUID?
    public let volume: UUID?

    public init(operation: Operation, disk: String, partition: UUID?, volume: UUID?) {
        self.operation = operation
        self.disk = disk
        self.partition = partition
        self.volume = volume
    }

    public var valid: Bool {
        (partition != nil || volume != nil) && disk.utf8.count <= 25 &&
            disk.wholeMatch(of: /disk[0-9]{1,9}s[1-9][0-9]{0,8}/) != nil
    }

    public func matches(_ info: [String: Any]) -> Bool {
        guard valid, info["DeviceIdentifier"] as? String == disk,
              info["DeviceNode"] as? String == "/dev/\(disk)",
              info["Internal"] as? Bool == false, info["Whole"] as? Bool == false,
              info["VirtualOrPhysical"] as? String == "Physical" else { return false }
        func uuid(_ key: String) -> UUID? { (info[key] as? String).flatMap(UUID.init(uuidString:)) }
        // VolumeUUID can disappear after unmount. Never accept a mismatch, or a missing sole ID.
        if let partition, uuid("DiskUUID") != partition { return false }
        if let volume, partition == nil || info["VolumeUUID"] != nil, uuid("VolumeUUID") != volume { return false }
        return true
    }
}

public struct MountInstallation: Sendable {
    public static let hostID = "io.hoochanlon.github"
    public static let helperID = hostID + ".MountHelper"
    public static let driverID = hostID + ".NTFSDriver"
    public let app: URL
    public let service: String
    public let team: String
    public var plist: String { service + ".plist" }
    public var driver: URL { app.appendingPathComponent("Contents/MacOS/NigateNTFSDriver") }
    public var helper: URL { app.appendingPathComponent("Contents/MacOS/NigateMountHelper") }

    public init?(app: URL, team: String) {
        guard team.wholeMatch(of: /[A-Z0-9]{10}/) != nil else { return nil }
        switch app.path {
        case "/Applications/Nigate.app": service = Self.helperID + ".full"
        case "/Applications/Nigate-Lite.app": service = Self.helperID + ".lite"
        default: return nil
        }
        self.app = app
        self.team = team
    }

    public func requirement(_ id: String) -> String {
        // Apple Developer ID Application, not merely an arbitrary certificate with the same OU.
        "anchor apple generic and identifier \"\(id)\" and certificate leaf[subject.OU] = \"\(team)\" " +
        "and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and !(entitlement[\"com.apple.security.get-task-allow\"] exists)"
    }

    public static func currentTeam() -> String? {
        var code: SecCode?
        var file: SecStaticCode?
        var info: CFDictionary?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &file) == errSecSuccess, let file,
              SecCodeCopySigningInformation(file, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess
        else { return nil }
        return (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
    }

    public func signed(_ url: URL, as id: String) -> Bool {
        var code: SecStaticCode?
        var rule: SecRequirement?
        guard url.resolvingSymlinksInPath().path == url.path,
              SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(requirement(id) as CFString, [], &rule) == errSecSuccess, let rule
        else { return false }
        return SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures), rule) == errSecSuccess
    }

    /// The helper must never launch a tool from a writable Homebrew prefix or user-owned app.
    public var installed: Bool {
        let contents = app.appendingPathComponent("Contents")
        let daemon = contents.appendingPathComponent("Library/LaunchDaemons/\(plist)")
        for url in [app, contents, helper.deletingLastPathComponent(), helper, driver,
                    contents.appendingPathComponent("MacOS/Nigate"), contents.appendingPathComponent("Library"),
                    daemon.deletingLastPathComponent(), daemon] {
            var st = stat()
            guard lstat(url.path, &st) == 0, st.st_uid == 0, st.st_mode & 0o022 == 0,
                  st.st_mode & S_IFMT == S_IFDIR || st.st_mode & S_IFMT == S_IFREG else { return false }
            if let acl = acl_get_file(url.path, ACL_TYPE_EXTENDED) {
                defer { acl_free(UnsafeMutableRawPointer(acl)) }
                var entry: acl_entry_t?
                if acl_get_entry(acl, Int32(ACL_FIRST_ENTRY.rawValue), &entry) == 0 { return false }
            } else if errno != ENOENT { return false }
        }
        return signed(helper, as: Self.helperID) && signed(driver, as: Self.driverID) && signed(app, as: Self.hostID)
    }
}
