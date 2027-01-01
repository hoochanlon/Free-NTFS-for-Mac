import AppKit
import Observation

/// 下载归应用所有，关闭弹出面板、切换标签或收起主窗口均不取消下载。
@MainActor @Observable
final class AppUpdates {
    enum Phase {
        case idle, checking, checked, downloading(Int64), verifying, ready(DownloadedUpdate), failed(String)
    }

    var isPanelPresented = false
    private(set) var release: UpdateRelease?
    private(set) var phase: Phase = .idle
    private(set) var downloadSource: UpdateDownloadSource = .github
    @ObservationIgnored private var transfer: Task<Void, Never>?

    var busy: Bool {
        switch phase {
        case .checking, .downloading, .verifying: true
        default: false
        }
    }

    var readyFile: URL? {
        guard case .ready(let result) = phase else { return nil }
        return result.file
    }

    var isReady: Bool { readyFile != nil }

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
        await check(inApp: NigateBuildConfig.downloadsUpdates) {
            try await UpdateService.latest(current: appVersion, lite: lite, publicKey: NigateBuildConfig.updatePublicKey)
        }
    }

    func check(inApp: Bool, directory: URL? = nil, latest: () async throws -> UpdateRelease) async -> AppToast {
        guard !busy else { return AppToast(text: status) }
        release = nil
        phase = .checking
        do {
            let result = try await latest()
            release = result
            // 本地文件不可用不影响展示发布信息；浏览器模式无需访问「下载」目录。
            if inApp, let package = result.package,
               let existing = try? await UpdateService.existingDownload(package, source: downloadSource, directory: directory) {
                phase = .ready(existing)
            } else {
                phase = .checked
            }
            return AppToast(text: status)
        } catch {
            phase = .failed(error is UpdateError ? "about.invalidRelease" : "about.checkFailed")
            return AppToast(text: status, isError: true)
        }
    }

    func selectSource(_ source: UpdateDownloadSource) {
        guard source != downloadSource, release?.package != nil else { return }
        switch phase {
        case .checked, .failed:
            downloadSource = source
        case .downloading:
            // 不拼接两个来源的部分文件；旧任务的回调在取消后不会覆盖新进度。
            cancel()
            downloadSource = source
            download()
        default: break
        }
    }

    func download() {
        guard !busy, !isReady, let package = release?.package else { return }
        let source = downloadSource
        phase = .downloading(0)
        transfer = Task { [weak self] in
            do {
                let result = try await UpdateService.download(package, source: source) { [weak self] bytes in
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
                isPanelPresented = false
            } else {
                phase = .failed("update.openFailed")
            }
        } catch {
            phase = .failed("update.invalid")
        }
    }
}
