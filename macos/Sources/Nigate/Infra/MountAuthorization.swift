import Foundation
import Combine
import Security
import ServiceManagement
import NigateMountIPC

/// One connection represents one grant. Only the decision to keep a grant is persisted.
@MainActor
final class MountAuthorization: ObservableObject {
    enum Status: String { case unavailable, missing, pending, enabled, broken }
    @Published private(set) var status: Status = .unavailable
    @Published private(set) var active = false
    private var connection: NSXPCConnection?
    private var generation = UUID()
    private var verifying = false

    enum InstallationIssue: String, Error, CaseIterable {
        case sourceBuild, freshProfile, signing, location, components, unverified
    }
    private(set) var installationIssue: InstallationIssue?

    // 沿用同一套安装校验，只保留失败原因供设置页显示，不在视图渲染时重新验签。
    nonisolated static func checkInstallation() -> Result<MountInstallation, InstallationIssue> {
        let app = Bundle.main.bundleURL
        guard app.pathExtension == "app" else { return .failure(.sourceBuild) }
        guard !NigateProfile.current.isFresh else { return .failure(.freshProfile) }
        guard Bundle.main.bundleIdentifier == MountInstallation.hostID else { return .failure(.unverified) }
        guard let team = MountInstallation.currentTeam() else { return .failure(.signing) }
        guard let install = MountInstallation(app: app, team: team) else { return .failure(.location) }
        guard install.installed else {
            let files = FileManager.default
            if !files.fileExists(atPath: install.helper.path) || !files.fileExists(atPath: install.driver.path) {
                return .failure(.components)
            }
            return .failure(.unverified)
        }
        return .success(install)
    }

    private func recordInstallation(_ result: Result<MountInstallation, InstallationIssue>) -> MountInstallation? {
        switch result {
        case .success(let install):
            installationIssue = nil
            return install
        case .failure(let issue):
            installationIssue = issue
            return nil
        }
    }

    private static func serviceStatus(_ install: MountInstallation?) -> Status {
        guard let install else { return .unavailable }
        switch SMAppService.daemon(plistName: install.plist).status {
        case .notRegistered: return .missing
        case .requiresApproval: return .pending
        case .enabled: return .enabled
        default: return .broken
        }
    }

    func refresh() async {
        guard !verifying else { return }
        verifying = true
        let result = await Task.detached(priority: .utility) { Self.checkInstallation() }.value
        status = Self.serviceStatus(recordInstallation(result))
        if status != .enabled { revoke() }
        verifying = false
    }

    func updateRegistration(install: Bool, requireEnabled: Bool = false) throws {
        guard let current = recordInstallation(Self.checkInstallation()) else {
            revoke()
            status = .unavailable
            throw Self.unavailable
        }
        let service = SMAppService.daemon(plistName: current.plist)
        defer {
            status = Self.serviceStatus(current)
            if status != .enabled { revoke() }
        }
        if requireEnabled && service.status != .enabled { throw Self.unavailable }
        if install {
            if service.status == .notRegistered || service.status == .notFound { try service.register() }
            if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            guard service.status == .enabled || service.status == .requiresApproval else { throw Self.unavailable }
        } else {
            revoke()
            try service.unregister()
        }
    }

    /// Full and Lite have separate daemons even though they share user preferences.
    static func unregisterForRemoval(at app: URL) throws -> (() throws -> Void)? {
        guard app == Bundle.main.bundleURL, let team = MountInstallation.currentTeam(),
              let install = MountInstallation(app: app, team: team) else { return nil }
        let service = SMAppService.daemon(plistName: install.plist)
        guard service.status == .enabled || service.status == .requiresApproval else { return nil }
        try service.unregister()
        return { try service.register() }
    }

    func openApprovalSettings() {
        guard status == .pending else { return }
        SMAppService.openSystemSettingsLoginItems()
    }

    func revoke() {
        generation = UUID()
        active = false
        let old = connection
        connection = nil
        old?.invalidate()
    }

    private static var unavailable: AppError { .userMessage(L10n.systemAuthorizationUnavailable) }

    func perform(_ request: MountRequest, keep: Bool, started: () -> Void) async throws {
        let id = generation
        let check = await Task.detached(priority: .userInitiated) { Self.checkInstallation() }.value
        let install = recordInstallation(check)
        status = Self.serviceStatus(install)
        guard let install, status == .enabled else { revoke(); throw Self.unavailable }
        guard id == generation, !Task.isCancelled else { throw AppError.cancelled }
        defer { if !keep && generation == id { revoke() } }
        let token: AdminGrant?
        let peer: NSXPCConnection
        if keep, active, let existing = connection {
            peer = existing
            token = nil
        } else {
            let result = await Task.detached(priority: .userInitiated) { AdminGrant.acquire() }.value
            guard id == generation, !Task.isCancelled else { throw AppError.cancelled }
            switch result {
            case .success(let grant): token = grant
            case .failure(.cancelled): throw AppError.cancelled
            case .failure(.denied): throw Self.unavailable
            }
            peer = NSXPCConnection(machServiceName: install.service, options: .privileged)
            peer.setCodeSigningRequirement(install.requirement(MountInstallation.helperID))
            peer.remoteObjectInterface = NSXPCInterface(with: MountEndpoint.self)
            let disconnected: @Sendable () -> Void = { [weak self] in
                Task { @MainActor in
                    if let self, self.generation == id { self.revoke() }
                }
            }
            peer.interruptionHandler = disconnected
            peer.invalidationHandler = disconnected
            connection = peer
            peer.resume()
        }
        let payload = try JSONEncoder().encode(request)
        started()
        let result = await Self.send(payload, via: peer, grant: token?.data)
        withExtendedLifetime(token) {}
        guard id == generation else { throw Self.unavailable }
        guard result == .success else {
            revoke()
            switch result {
            case .unsupported: throw AppError.userMessage(L10n.t("settings.authorization.unsupported"))
            case .failed: throw AppError.userMessage(L10n.t("settings.authorization.operationFailed"))
            default: throw Self.unavailable
            }
        }
        active = keep
    }

    private static func send(_ payload: Data, via peer: NSXPCConnection, grant: Data?) async -> MountReply {
        await withCheckedContinuation { continuation in
            let reply = MountCompletion(continuation)
            let proxy = peer.remoteObjectProxyWithErrorHandler { _ in reply.finish(.unauthorized) }
            guard let endpoint = proxy as? MountEndpoint else { reply.finish(.unauthorized); return }
            endpoint.perform(payload, authorization: grant) { reply.finish(MountReply(rawValue: $0) ?? .failed) }
            DispatchQueue.global().asyncAfter(deadline: .now() + 120) { reply.finish(.failed) }
        }
    }
}

/// The temporary authorization reference stays alive until the server checks it. The
/// external form is never persisted, placed on the command line or reused across XPC sessions.
private final class AdminGrant: @unchecked Sendable {
    enum Failure: Error { case cancelled, denied }
    let data: Data
    private let reference: AuthorizationRef

    private init(_ reference: AuthorizationRef, data: Data) {
        self.reference = reference
        self.data = data
    }

    deinit { AuthorizationFree(reference, [.destroyRights]) }

    static func acquire() -> Result<AdminGrant, Failure> {
        var ref: AuthorizationRef?
        guard AuthorizationCreate(nil, nil, [], &ref) == errAuthorizationSuccess, let ref else {
            return .failure(.denied)
        }
        let status = MountRight.check(ref, interactive: true)
        var external = AuthorizationExternalForm()
        guard status == errAuthorizationSuccess,
              AuthorizationMakeExternalForm(ref, &external) == errAuthorizationSuccess else {
            AuthorizationFree(ref, [.destroyRights])
            return .failure(status == errAuthorizationCanceled ? .cancelled : .denied)
        }
        return .success(AdminGrant(ref, data: withUnsafeBytes(of: &external) { Data($0) }))
    }
}

/// The XPC error handler, normal reply and timeout can race.
private final class MountCompletion: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<MountReply, Never>?

    init(_ continuation: CheckedContinuation<MountReply, Never>) { self.continuation = continuation }

    func finish(_ result: MountReply) {
        let pending = lock.withLock {
            defer { continuation = nil }
            return continuation
        }
        pending?.resume(returning: result)
    }
}
