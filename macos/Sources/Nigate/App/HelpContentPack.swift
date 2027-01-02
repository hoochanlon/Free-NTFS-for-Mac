import Foundation
import Observation

/// 由 AppModel 持有，切换页面、关闭手册或切换语言都不影响正在进行的下载。
@MainActor @Observable
final class HelpContentPack {
    enum Phase: Equatable {
        case idle, preparing, downloading(Int64, Int64, Int64), verifying, installing, ready
        case failed(String), current, update(String)
    }

    private(set) var phase = Phase.idle
    private(set) var installed: InstalledGuidePack?
    private(set) var revision = 0
    var source: UpdateDownloadSource = .github
    private let store: GuidePackStore
    private let configuration: URLSessionConfiguration
    private let publicKey: String
    private let localReference: GuidePackReference?
    private(set) var lastAttemptWasLocal = false
    @ObservationIgnored private var transfer: Task<Void, Never>?
    @ObservationIgnored var didChange: (() -> Void)?
    private(set) var version = Bundle.main.object(forInfoDictionaryKey: "Cyberpunk2027Version") as? String
    private(set) var size = Bundle.main.object(forInfoDictionaryKey: "Cyberpunk2027Size") as? Int64

    var showsCard: Bool { installed == nil || phase == .ready }
    var busy: Bool {
        switch phase {
        case .preparing, .downloading, .verifying, .installing: true
        default: false
        }
    }

    init(store: GuidePackStore = .standard, configuration: URLSessionConfiguration = .ephemeral,
         publicKey: String = NigateBuildConfig.updatePublicKey, localReference: GuidePackReference? = .standard) {
        self.store = store
        self.configuration = configuration
        self.publicKey = publicKey
        self.localReference = localReference
        installed = store.installed()
        L10n.guideSource.set(installed.map(L10n.GuideSource.installed) ?? .none)
    }

    func read() {
        guard phase == .ready else { return }
        phase = .idle
        revision += 1
    }

    func remove() {
        guard !busy else { return }
        do {
            try store.remove()
            activate(nil)
        } catch { phase = .failed("dlc.removeFailed") }
    }

    private func activate(_ pack: InstalledGuidePack?) {
        let firstInstall = installed == nil && pack != nil
        installed = pack
        L10n.guideSource.set(pack.map(L10n.GuideSource.installed) ?? .none)
        didChange?()
        phase = firstInstall ? .ready : .idle
        if !firstInstall { revision += 1 }
    }

    func cancel() {
        guard busy, phase != .installing else { return }
        transfer?.cancel()
    }

    func installLocal(_ file: URL) {
        guard transfer == nil, phase != .ready else { return }
        lastAttemptWasLocal = true
        guard file.isFileURL, let candidate = GuidePackRelease.version(of: file.lastPathComponent) else {
            phase = .failed("dlc.localName")
            return
        }
        guard installed?.version.compare(candidate, options: .numeric) != .orderedDescending else {
            phase = .failed("dlc.older")
            return
        }
        phase = .verifying
        transfer = Task {
            defer { transfer = nil }
            do {
                try Task.checkCancellation()
                let (pack, bytes) = try await store.installLocal(file, version: candidate, publicKey: publicKey,
                                                                 reference: localReference) {
                    try Task.checkCancellation()
                    self.phase = .installing
                }
                version = pack.version
                size = bytes
                activate(pack)
            } catch {
                if Task.isCancelled { phase = .idle; return }
                switch error {
                case LocalGuidePackError.signature: phase = .failed("dlc.signature")
                case LocalGuidePackError.untrusted: phase = .failed("dlc.untrusted")
                case is CocoaError, is POSIXError: phase = .failed("dlc.storageError")
                default: phase = .failed("dlc.invalid")
                }
            }
        }
    }

    func start(checkOnly: Bool = false) {
        guard transfer == nil else { return }
        lastAttemptWasLocal = false
        phase = .preparing
        transfer = Task { [source] in
            defer { transfer = nil }
            do {
                let release = try await GuidePackRelease.latest(publicKey: publicKey, configuration: configuration)
                try Task.checkCancellation()
                let comparison = installed?.version.compare(release.version, options: .numeric)
                guard comparison != .orderedDescending else { throw UpdateError.invalidRelease }
                size = release.package.size
                version = release.version
                if checkOnly {
                    phase = comparison == .orderedAscending ? .update(release.version) : .current
                    return
                }
                let fm = FileManager.default
                let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
                try fm.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
                defer { try? fm.removeItem(at: folder) }
                let total = release.package.size
                phase = .downloading(0, total, 0)
                let start = ProcessInfo.processInfo.systemUptime
                let download = try await UpdateService.download(release.package, source: source,
                                                                 configuration: configuration, directory: folder) { bytes in
                    let elapsed = max(0.1, ProcessInfo.processInfo.systemUptime - start)
                    self.phase = .downloading(bytes, total, Int64(Double(bytes) / elapsed))
                } verifying: { self.phase = .verifying }
                try Task.checkCancellation()
                phase = .installing
                let pack = try await store.unpack(download, version: release.version)
                activate(pack)
            } catch {
                if Task.isCancelled { phase = .idle; return }
                switch error {
                case UpdateError.invalidRelease: phase = .failed("dlc.unavailable")
                case UpdateError.verificationFailed: phase = .failed("dlc.invalid")
                case is CocoaError, is POSIXError: phase = .failed("dlc.storageError")
                default: phase = .failed(phase == .installing ? "dlc.invalid" : "dlc.failed")
                }
            }
        }
    }
}

private extension GuidePackStore {
    // 解压及目录校验在主线程外执行；下载器只返回已完成大小、摘要和可选签名校验的文件。
    func unpack(_ download: DownloadedUpdate, version: String) async throws -> InstalledGuidePack {
        try install(zip: download.file, version: version)
    }
}
