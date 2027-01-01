import SwiftUI
import AppKit

// 系统 popover 以屏幕为边界；改为把入口位置传给所属窗口，在窗口内排版。
private struct UpdatePanelSource: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

enum UpdatePanelLayout {
    /// 在标题下方为更新面板预留空间；窗口过矮时优先保证正文可以滚动。
    static func area(in size: CGSize, source: CGRect, compact: Bool) -> CGRect {
        let inset: CGFloat = 16
        let width = min(compact ? 296 : 456, max(0, size.width - 2 * inset))
        let x = max(inset, min(source.midX - width / 2, size.width - inset - width))
        let bottom = size.height - inset
        let belowTitle = max(inset, source.maxY + 8)
        let top = bottom - belowTitle >= 260 ? belowTitle : inset
        return CGRect(x: x, y: top, width: width, height: min(480, max(0, bottom - top)))
    }
}

extension View {
    func updatePanelSource() -> some View {
        anchorPreference(key: UpdatePanelSource.self, value: .bounds) { $0 }
    }

    @MainActor func updatePanelOverlay(_ updates: AppUpdates) -> some View {
        let presented = updates.isPanelPresented
        return dialogBackgroundLocked(presented)
            .disabled(presented)
            .accessibilityHidden(presented)
            .overlayPreferenceValue(UpdatePanelSource.self) { source in
                if presented, let source {
                    GeometryReader { proxy in
                        let panel = UpdatePanel(updates: updates)
                        let area = UpdatePanelLayout.area(in: proxy.size, source: proxy[source],
                                                          compact: panel.statusOnly)
                        Color.clear.contentShape(Rectangle())
                            .onTapGesture { updates.isPanelPresented = false }
                        panel
                            .frame(width: area.width)
                            .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 12))
                            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.12)) }
                            .frame(height: area.height, alignment: .top)
                            .offset(x: area.minX, y: area.minY)
                    }
                }
            }
            .onDisappear { updates.isPanelPresented = false }
    }
}

/// Text 负责行内样式；标题层级、段落和列表缩进需按 Markdown 的块结构单独布局。
struct UpdateReleaseNotes: View {
    let markdown: String

    struct Block {
        var text: AttributedString
        var heading: Int?
        var marker: String?
        var depth = 0
        var quoted = false
        var code = false
    }

    nonisolated static func blocks(_ source: String) -> [Block] {
        guard let parsed = try? AttributedString(markdown: source) else {
            return [Block(text: AttributedString(source))]
        }
        var seenItems = Set<Int>()
        return parsed.runs[\.presentationIntent].map { intent, range in
            var text = AttributedString(parsed[range])
            text.presentationIntent = nil
            // 说明来自远端，不允许其中的链接启动本机应用或打开本地文件。
            for (url, span) in text.runs[\.link] {
                if let url, url.scheme?.lowercased() != "https" || url.host == nil {
                    text[span].link = nil
                }
            }
            var block = Block(text: text)
            var ordered = false
            for component in (intent?.components ?? []).reversed() {
                switch component.kind {
                case .header(let level): block.heading = level
                case .blockQuote: block.quoted = true
                case .codeBlock: block.code = true
                case .orderedList: ordered = true
                case .unorderedList: ordered = false
                case .listItem(let number):
                    block.depth += 1
                    // 同一列表项里的后续段落保留缩进，但不重复显示序号。
                    block.marker = seenItems.insert(component.identity).inserted ? (ordered ? "\(number)." : "•") : nil
                default: break
                }
            }
            return block
        }
    }

    var body: some View {
        let blocks = Self.blocks(markdown)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(blocks.indices, id: \.self) { index in
                let block = blocks[index]
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if block.depth > 0 {
                        Text(verbatim: block.marker ?? "")
                            .fixedSize().frame(minWidth: 12, alignment: .trailing)
                            .foregroundStyle(.secondary)
                    }
                    if let level = block.heading {
                        Text(block.text)
                            .font(level <= 2 ? .title3.bold() : .headline)
                            .accessibilityAddTraits(.isHeader)
                    } else {
                        Text(block.text)
                            .font(block.code ? .body.monospaced() : .body)
                            .foregroundStyle(block.quoted ? .secondary : .primary)
                    }
                }
                .padding(.leading, CGFloat(min(5, max(0, block.depth - 1))) * 18)
                .padding(.leading, block.quoted ? 10 : 0)
                .overlay(alignment: .leading) {
                    if block.quoted { Capsule().fill(.tertiary).frame(width: 3) }
                }
            }
        }
        .lineSpacing(2)
        .textSelection(.enabled)
    }
}

// 更新界面跟随 Nigate 的语言选择，而非系统区域设置。
private enum UpdateFormat {
    static var locale: Locale { Locale(identifier: L10n.language.rawValue) }

    static func size(_ bytes: Int64) -> String {
        bytes.formatted(.byteCount(style: .file).locale(locale))
    }

    static func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)).locale(locale))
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
            Button { updates.isPanelPresented = true } label: {
                switch updates.phase {
                case .downloading(let received):
                    let fraction = Double(received) / Double(updates.release?.package?.size ?? 1)
                    HStack(spacing: 5) {
                        ProgressView(value: fraction).progressViewStyle(.circular).controlSize(.small)
                        Text(verbatim: UpdateFormat.percent(fraction)).monospacedDigit()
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

extension UpdatePackage {
    // 只显示本地预设的命令，不拼接发布说明、远端文件名或下载目录。
    var installationCommand: String {
        url.lastPathComponent.hasPrefix("Nigate-Lite-")
            ? "xattr -cr /Applications/Nigate-Lite.app"
            : "xattr -cr /Applications/Nigate.app"
    }
}

// 触控板模式下 SwiftUI 的 .visible 仍会自动淡出。仅为溢出的更新内容保留可拖动的右侧滚动条。
private struct UpdateScrollBar: NSViewRepresentable {
    final class Marker: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil, let scroll = enclosingScrollView else { return }
            scroll.scrollerStyle = .legacy
            scroll.autohidesScrollers = false
        }
    }

    func makeNSView(context: Context) -> Marker { Marker() }
    func updateNSView(_ nsView: Marker, context: Context) {}
}

private struct UpdatePanel: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openURL) private var openURL

    private func actionRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 8, content: content)
            .font(.body)
            .controlSize(.regular)
    }

    private func webButton(_ key: String, _ destination: String) -> some View {
        Button(L10n.t(key)) {
            if let url = URL(string: destination) { openURL(url) }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .accessibilityAddTraits(.isLink)
    }
    let updates: AppUpdates

    var statusOnly: Bool {
        if case .checked = updates.phase { return updates.release?.comparison != .orderedAscending }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if updates.busy { ProgressView().controlSize(.small) }
                Text(updates.status).font(.headline).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button { updates.isPanelPresented = false } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .accessibilityLabel(L10n.t("menu.close"))
                    .keyboardShortcut(.cancelAction)
            }
            if let release = updates.release, release.comparison == .orderedAscending {
                let hasNotes = !release.notes.isEmpty && !updates.busy && !updates.isReady
                ViewThatFits(in: .vertical) {
                    details(release, showNotes: hasNotes).fixedSize(horizontal: false, vertical: true)
                    if hasNotes {
                        VStack(alignment: .leading, spacing: 12) {
                            details(release, showNotes: false).fixedSize(horizontal: false, vertical: true)
                            scrollable { UpdateReleaseNotes(markdown: release.notes) }
                                .frame(minHeight: 80, idealHeight: 80)
                        }
                    }
                    // 窗口过矮时一起滚动，避免操作区挤掉全部正文。
                    scrollable { details(release, showNotes: hasNotes) }
                }
            }
            if !statusOnly {
                Divider()
                actionRow {
                    webButton("about.viewReleases", githubReleases)
                    Spacer()
                    if !updates.busy {
                        Button(L10n.t("about.checkUpdates")) { Task { await model.checkUpdates() } }
                    }
                }
            }
        }
        .padding(statusOnly ? 12 : 18)
    }

    private func scrollable<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView(.vertical) {
            content()
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 6)
                .background { UpdateScrollBar().allowsHitTesting(false) }
        }
        .scrollIndicators(.visible, axes: .vertical)
    }

    private func details(_ release: UpdateRelease, showNotes: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let package = release.package {
                packageDetails(package)
            } else {
                Text(L10n.t("update.unavailable")).foregroundStyle(.secondary)
            }
            if showNotes {
                UpdateReleaseNotes(markdown: release.notes)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var sourcePicker: some View {
        let title = Text(L10n.t("update.source"))
        let direct = L10n.t("update.direct")
        let proxy = L10n.t("update.proxy")
        return HStack {
            title.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            Picker(selection: Binding(
                get: { updates.downloadSource }, set: { updates.selectSource($0) }
            )) {
                Text(verbatim: "GitHub").accessibilityLabel(direct).tag(UpdateDownloadSource.github)
                Text(verbatim: "GH-Proxy").accessibilityLabel(proxy).tag(UpdateDownloadSource.ghProxy)
            } label: { title }
            .labelsHidden()
            .pickerStyle(.segmented)
            .controlSize(.regular)
            .fixedSize()
        }
    }

    @ViewBuilder private func packageDetails(_ package: UpdatePackage) -> some View {
        let size = UpdateFormat.size(package.size)
        let name = updates.readyFile?.lastPathComponent ?? package.url.lastPathComponent
        Text(verbatim: "\(name) · \(size)").foregroundStyle(.secondary)
        switch updates.phase {
        case .downloading(let received):
            let fraction = Double(received) / Double(package.size)
            sourcePicker
            Text(L10n.t("update.switchRestarts"))
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ProgressView(value: fraction).progressViewStyle(.linear)
            actionRow {
                Text(verbatim: UpdateFormat.percent(fraction)).monospacedDigit()
                Text(verbatim: "\(UpdateFormat.size(received)) / \(size)")
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L10n.t("dialog.cancel")) { updates.cancel() }
            }
        case .verifying:
            ProgressView().progressViewStyle(.linear)
        case .ready(let result):
            Text(L10n.t("update.instructions"))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Text(verbatim: package.installationCommand)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                CopyCommandButton(command: package.installationCommand)
            }
            .padding(8)
            .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            webButton("update.safety", "https://support.apple.com/102445")
            actionRow {
                Button(L10n.t("update.reveal")) {
                    NSWorkspace.shared.activateFileViewerSelecting([result.file])
                }
                Spacer()
                Button(L10n.t("update.open")) { Task { await updates.openPackage() } }
                    .buttonStyle(.borderedProminent)
            }
        case .checking:
            EmptyView()
        default:
            Text(L10n.t(package.publicKey == nil ? "update.digestOnly" : "update.signed"))
                .font(.callout).foregroundStyle(.secondary)
            sourcePicker
            actionRow {
                Button(L10n.t("update.later")) { updates.isPanelPresented = false }
                Spacer()
                Button(L10n.t("update.download")) { updates.download() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
