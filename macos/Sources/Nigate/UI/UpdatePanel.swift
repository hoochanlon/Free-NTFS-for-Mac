import SwiftUI
import AppKit

extension View {
    @MainActor func updatePopover(_ updates: AppUpdates, at anchor: AppUpdates.Anchor) -> some View {
        let presented = updates.anchor == anchor
        return popover(isPresented: Binding(
            get: { presented },
            set: { shown in
                if !shown, updates.anchor == anchor { updates.anchor = nil }
            }
        ), arrowEdge: anchor == .title ? .top : .bottom) {
            UpdatePanel(updates: updates)
        }
    }
}

struct UpdateIndicator: View {
    let updates: AppUpdates

    private var showsIndicator: Bool {
        switch updates.phase {
        case .idle, .checking: false
        case .checked: updates.release?.comparison == .orderedAscending
        default: true
        }
    }

    var body: some View {
        if NigateBuildConfig.downloadsUpdates && showsIndicator {
            Button { updates.anchor = .title } label: {
                switch updates.phase {
                case .downloading(let received):
                    let fraction = Double(received) / Double(updates.release?.package?.size ?? 1)
                    HStack(spacing: 5) {
                        ProgressView(value: fraction).progressViewStyle(.circular).controlSize(.small)
                        Text(fraction, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                    }
                case .verifying: ProgressView().controlSize(.small)
                case .failed: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
                case .ready: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                case .checked where updates.release?.comparison == .orderedAscending:
                    Image(systemName: "arrow.down.circle.fill")
                default: EmptyView()
                }
            }
            .foregroundStyle(Color.accentColor)
            .buttonStyle(.plain)
            .accessibilityLabel(updates.status)
            .background(TitleBarClickThroughFix())
        }
    }
}

private struct UpdatePanel: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openURL) private var openURL

    private func webButton(_ key: String, _ destination: String) -> some View {
        Button(L10n.t(key)) {
            if let url = URL(string: destination) { openURL(url) }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .accessibilityAddTraits(.isLink)
    }
    let updates: AppUpdates

    private var statusOnly: Bool {
        if case .checked = updates.phase { return updates.release?.comparison != .orderedAscending }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if updates.busy { ProgressView().controlSize(.small) }
                Text(updates.status).font(.headline).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button { updates.anchor = nil } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .accessibilityLabel(L10n.t("menu.close"))
                    .keyboardShortcut(.cancelAction)
            }
            if let release = updates.release, release.comparison == .orderedAscending {
                if let package = release.package {
                    packageDetails(package)
                } else {
                    Text(L10n.t("update.unavailable")).foregroundStyle(.secondary)
                }
                if !release.notes.isEmpty, !updates.busy, !updates.isReady {
                    ScrollView {
                        Text(verbatim: release.notes).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 108)
                }
            }
            if !statusOnly {
                Divider()
                HStack {
                    webButton("about.viewReleases", githubReleases)
                    Spacer()
                    if !updates.busy {
                        Button(L10n.t("about.checkUpdates")) { Task { await model.checkUpdates(refresh: true) } }
                    }
                }
                .controlSize(.small)
            }
        }
        .padding(statusOnly ? 12 : 18)
        .frame(width: statusOnly ? 280 : 408)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func packageDetails(_ package: UpdatePackage) -> some View {
        let size = ByteCountFormatter.string(fromByteCount: package.size, countStyle: .file)
        Text(verbatim: "\(package.url.lastPathComponent) · \(size)").foregroundStyle(.secondary)
        switch updates.phase {
        case .downloading(let received):
            let fraction = Double(received) / Double(package.size)
            ProgressView(value: fraction).progressViewStyle(.linear)
            HStack {
                Text(fraction, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                Text(verbatim: "\(ByteCountFormatter.string(fromByteCount: received, countStyle: .file)) / \(size)")
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L10n.t("dialog.cancel")) { updates.cancel() }
            }
        case .verifying:
            ProgressView().progressViewStyle(.linear)
        default:
            Text(L10n.t(package.publicKey == nil ? "update.digestOnly" : "update.signed"))
                .font(.callout).foregroundStyle(.secondary)
            if case .ready(let result) = updates.phase {
                Text(L10n.t("update.instructions")).fixedSize(horizontal: false, vertical: true)
                webButton("update.safety", "https://support.apple.com/102445")
                HStack {
                    Button(L10n.t("update.reveal")) {
                        NSWorkspace.shared.activateFileViewerSelecting([result.file])
                    }
                    Spacer()
                    Button(L10n.t("update.open")) { Task { await updates.openPackage() } }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                HStack {
                    Button(L10n.t("update.later")) { updates.anchor = nil }
                    Spacer()
                    Button(L10n.t("update.download")) { updates.download() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }
}
