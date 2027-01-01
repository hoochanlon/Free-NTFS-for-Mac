import AppKit
import Observation

/// 下载归应用所有，关闭弹出面板、切换标签或收起主窗口均不取消下载。
@MainActor @Observable
final class AppUpdates {
    enum Anchor { case title, about }
    enum Phase {
        case idle, checking, checked, downloading(Int64), verifying, ready(DownloadedUpdate), failed(String)
    }

    var anchor: Anchor?
    private(set) var release: UpdateRelease?
    private(set) var phase: Phase = .idle
    @ObservationIgnored private var transfer: Task<Void, Never>?

    var busy: Bool {
        switch phase {
        case .checking, .downloading, .verifying: true
        default: false
        }
    }

    var isReady: Bool {
        if case .ready = phase { return true }
        return false
    }

    var status: String {
        switch phase {
        case .idle: return L10n.t("about.checkUpdates")
        case .checking: return L10n.t("about.checkingUpdates")
        case .downloading: return L10n.t("update.downloading")
        case .verifying: return L10n.t("update.verifying")
        case .ready: return L10n.t("update.ready")
        case .failed(let key): return L10n.t(key)
        case .checked:
            guard let release else { return L10n.t("about.invalidRelease") }
            switch release.comparison {
            case .orderedSame: return L10n.t("about.upToDate", ["version": appVersion])
            case .orderedDescending:
                return L10n.t("about.versionAhead", ["version": appVersion, "latestVersion": release.version])
            case .orderedAscending: return L10n.t("about.updateAvailable", ["version": release.version])
            }
        }
    }

    func check(lite: Bool) async -> AppToast {
        release = nil
        phase = .checking
        do {
            release = try await UpdateService.latest(current: appVersion, lite: lite, publicKey: NigateBuildConfig.updatePublicKey)
            phase = .checked
            return AppToast(text: status)
        } catch {
            phase = .failed(error is UpdateError ? "about.invalidRelease" : "about.checkFailed")
            return AppToast(text: status, isError: true)
        }
    }

    func download() {
        guard !busy, let package = release?.package else { return }
        phase = .downloading(0)
        transfer = Task { [weak self] in
            do {
                let result = try await UpdateService.download(package) { [weak self] bytes in
                    if !Task.isCancelled { self?.phase = .downloading(bytes) }
                } verifying: { [weak self] in
                    if !Task.isCancelled { self?.phase = .verifying }
                }
                if !Task.isCancelled { self?.phase = .ready(result) }
            } catch {
                if !Task.isCancelled {
                    self?.phase = .failed(error is UpdateError ? "update.invalid" : "update.downloadFailed")
                }
            }
            if !Task.isCancelled { self?.transfer = nil }
        }
    }

    func cancel() {
        guard case .downloading = phase else { return }
        transfer?.cancel()
        transfer = nil
        phase = .checked
    }

    func openPackage() async {
        guard case .ready(let result) = phase else { return }
        phase = .verifying
        do {
            try await result.revalidate()
            if NSWorkspace.shared.open(result.file) {
                phase = .ready(result)
                anchor = nil
            } else {
                phase = .failed("update.openFailed")
            }
        } catch {
            phase = .failed("update.invalid")
        }
    }
}
