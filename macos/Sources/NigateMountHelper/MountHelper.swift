import Foundation
import NigateMountIPC
import Security
import SystemConfiguration

/// One object per validated connection. No authorization is shared between clients or persisted.
private final class Session: NSObject, MountEndpoint {
    private static let operations = NSLock()
    private let installation: MountInstallation
    private let uid: uid_t
    private let gid: gid_t
    private var granted = false

    init(_ installation: MountInstallation, uid: uid_t, gid: gid_t) {
        self.installation = installation
        self.uid = uid
        self.gid = gid
    }

    private func validate(_ data: Data) -> Bool {
        var external = AuthorizationExternalForm()
        guard data.count == MemoryLayout.size(ofValue: external) else { return false }
        _ = withUnsafeMutableBytes(of: &external) { data.copyBytes(to: $0) }
        var reference: AuthorizationRef?
        guard AuthorizationCreateFromExternalForm(&external, &reference) == errAuthorizationSuccess,
              let reference else { return false }
        defer { AuthorizationFree(reference, [.destroyRights]) }
        // Check an existing right only. Never extend or request interaction in the daemon.
        return MountRight.check(reference, interactive: false) == errAuthorizationSuccess
    }

    func perform(_ request: Data, authorization: Data?, reply: @escaping (Int) -> Void) {
        let result: MountReply = Self.operations.withLock {
            var consoleUID: uid_t = 0
            guard SCDynamicStoreCopyConsoleUser(nil, &consoleUID, nil) != nil, consoleUID == uid,
                  installation.installed else {
                granted = false
                return .unauthorized
            }
            guard request.count <= 1024, let action = try? JSONDecoder().decode(MountRequest.self, from: request),
                  action.valid else { return .unsupported }
            if !granted { granted = authorization.map(validate) ?? false }
            guard granted else { return .unauthorized }
            return ExternalVolume(request: action, installation: installation, uid: uid, gid: gid).perform()
        }
        reply(result.rawValue)
    }
}

private final class Listener: NSObject, NSXPCListenerDelegate {
    let installation: MountInstallation
    init(_ installation: MountInstallation) { self.installation = installation }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection peer: NSXPCConnection) -> Bool {
        guard peer.effectiveUserIdentifier != 0 else { return false }
        peer.setCodeSigningRequirement(installation.requirement(MountInstallation.hostID))
        peer.exportedInterface = NSXPCInterface(with: MountEndpoint.self)
        peer.exportedObject = Session(installation, uid: peer.effectiveUserIdentifier, gid: peer.effectiveGroupIdentifier)
        peer.resume()
        return true
    }
}

@main
struct MountHelper {
    static func main() {
        // BundleProgram can be relative to its owning application. Resolve the running
        // image rather than trusting argv[0] or the host returned by Bundle.main.
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        var size = UInt32(buffer.count)
        guard geteuid() == 0, _NSGetExecutablePath(&buffer, &size) == 0 else { exit(EXIT_FAILURE) }
        let path = String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
        let executable = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        guard let team = MountInstallation.currentTeam(),
              let installation = MountInstallation(app: executable.deletingLastPathComponent()
                .deletingLastPathComponent().deletingLastPathComponent(), team: team),
              installation.helper.path == executable.path, installation.installed else { exit(EXIT_FAILURE) }
        let delegate = Listener(installation)
        let listener = NSXPCListener(machServiceName: installation.service)
        listener.delegate = delegate
        listener.resume()
        withExtendedLifetime((delegate, listener)) { dispatchMain() }
    }
}
