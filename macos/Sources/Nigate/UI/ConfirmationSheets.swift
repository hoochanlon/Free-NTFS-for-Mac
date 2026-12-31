import SwiftUI
import AppKit

struct WindowConfirm: Identifiable {
    struct Authorization {
        let path: String
        let note: String
    }

    let id = UUID()
    var title: String
    var message: String
    var authorization: Authorization? = nil
    var volumeRows: [String] = []
    var prefersWideLayout: Bool = false
    var symbol: String
    var critical: Bool
    var confirmTitle: String
    var cancellationNotice: DeviceNotice? = nil
    var deviceAction: DeviceAction? = nil
    var action: @MainActor () -> Void
}

struct DialogHeader: View {
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title3.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            if !message.isEmpty {
                Text(message)
                    .dialogMessageStyle()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct ConfirmationVolumeList: View {
    let rows: [String]
    private let visibleLimit = 5
    private let rowSpacing: CGFloat = 5

    var body: some View {
        let firstRows = VStack(alignment: .leading, spacing: rowSpacing) {
            ForEach(rows.indices.prefix(visibleLimit), id: \.self) { index in
                row(at: index)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)

        if rows.count > visibleLimit {
            // 用前五行的实际高度限定滚动区域，不依赖固定字号或行高。
            firstRows.hidden().overlay {
                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: rowSpacing) {
                        ForEach(rows.indices, id: \.self) { index in
                            row(at: index)
                        }
                    }
                    .padding(.trailing, 12)
                }
            }
        } else {
            firstRows
        }
    }

    private func row(at index: Int) -> some View {
        Text(verbatim: rows[index])
            .dialogMessageStyle()
            .lineLimit(1)
            .truncationMode(.middle)
    }
}

struct WindowConfirmCard: View {
    @EnvironmentObject private var model: AppModel
    let confirm: WindowConfirm

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            DialogHeader(title: confirm.title, message: confirm.message)
            if let authorization = confirm.authorization {
                HStack(spacing: 8) {
                    Image(systemName: confirm.symbol).foregroundStyle(.secondary)
                    Text(verbatim: authorization.path)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                Text(authorization.note)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !confirm.volumeRows.isEmpty {
                ConfirmationVolumeList(rows: confirm.volumeRows)
            }
            SheetConfirmationButtons {
                Button(L10n.t("dialog.cancel")) { model.cancelWindowConfirm() }
                    .keyboardShortcut(.cancelAction)
                Button(confirm.confirmTitle) { model.acceptWindowConfirm() }
                    .keyboardShortcut(.defaultAction)
                    .tint(confirm.critical ? Palette.error : nil)
            }
        }
        .windowConfirmChrome(width: confirm.prefersWideLayout ? 540 : 480)
    }
}

struct AppAlertCard: View {
    @EnvironmentObject private var model: AppModel
    let alert: AppAlert

    var inWindow: some View {
        windowConfirmChrome(width: 480).id(alert.id)
    }

    var inTray: some View {
        padding(22).frame(width: TrayLayout.width).id(alert.id)
    }

    private var icon: (name: String, color: Color) {
        switch alert.kind {
        case .error: (alert.symbol ?? "exclamationmark.circle.fill", alert.symbol == nil ? .red : .orange)
        case .warning: ("exclamationmark.triangle.fill", .orange)
        case .info: ("info.circle.fill", .accentColor)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // 保持短提示紧凑。长译文只滚动正文区域，始终露出关闭按钮。
            ViewThatFits(in: .vertical) {
                content.fixedSize(horizontal: false, vertical: true)
                ScrollView { content }
            }
            .frame(maxHeight: 400)
            .fixedSize(horizontal: false, vertical: true)
            Button(action: dismiss) {
                Text(L10n.t("dialog.ok")).frame(minWidth: 64)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .onExitCommand(perform: dismiss)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon.name)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(icon.color)
                    .frame(width: 44, height: 44)
                    .background(icon.color.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(alert.title)
                        .font(.title2.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(verbatim: alert.message).dialogMessageStyle().lineSpacing(2)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if let snippet = alert.snippet {
                snippetRow(snippet)
            }
            if let volume = alert.volume {
                HStack(spacing: 8) {
                    Image(systemName: "externaldrive.fill")
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                    Text(verbatim: volume)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
            }
            if !alert.hints.isEmpty {
                VStack(alignment: .leading, spacing: 11) {
                    ForEach(alert.hints, id: \.self) { hint in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Image(systemName: hint.symbol)
                                .foregroundStyle(.secondary)
                                .frame(width: 18)
                                .accessibilityHidden(true)
                            Text(hint.text)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.body)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func snippetRow(_ snippet: AppAlert.Snippet) -> some View {
        let isCommand = if case .command = snippet { true } else { false }
        return HStack(spacing: 8) {
            Image(systemName: isCommand ? "terminal" : "folder")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            ScrollView(.horizontal, showsIndicators: false) {
                Text(verbatim: snippet.text)
                    .font(.system(.body, design: .monospaced))
                    .fixedSize()
                    .textSelection(.enabled)
            }
            .fixedSize(horizontal: false, vertical: true)
            CopyCommandButton(command: snippet.text, label: L10n.t(isCommand ? "dependencies.copyCommand" : "menu.copy"))
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 5)
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
    }

    private func dismiss() {
        model.dismissAlert(alert.id)
    }
}

struct SheetConfirmationButtons<Buttons: View>: View {
    var spacing: CGFloat? = nil
    @ViewBuilder let buttons: Buttons

    var body: some View {
        // 在候选布局外右对齐，避免把 Spacer 旁的额外间距算进按钮所需宽度。
        ViewThatFits(in: .horizontal) {
            HStack(spacing: spacing) { buttons }
            HStack(spacing: 6) { buttons }.controlSize(.regular)
            VStack(alignment: .trailing) { buttons }
        }
        .controlSize(.large)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

struct QuitConfirmSheet: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "power.circle")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Palette.error)
                Text(L10n.t("tray.quitConfirmTitle"))
                    .font(.title2.weight(.semibold))
            }
            Text(L10n.t("tray.quitConfirmMessage"))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button(L10n.t("dialog.cancel")) { model.cancelQuit() }
                    .keyboardShortcut(.cancelAction)
                Button(L10n.t("tray.quit")) { model.confirmQuit() }
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.error)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .windowConfirmChrome()
    }
}

extension View {
    fileprivate func dialogMessageStyle() -> some View {
        font(.body)
            .foregroundStyle(.secondary)
    }

    /// 保留实底隔开遮罩下的设备文字，只在弹窗圆角内叠加当前皮肤。
    func windowConfirmChrome(width: CGFloat = 420) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return padding(24)
            .frame(width: width)
            .background {
                // 只给弹窗底板投影，避免文字和按钮在弹窗内部也投出阴影。
                shape.fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(color: .black.opacity(0.38), radius: 28, y: 12)
                    .overlay { SkinBackground(surface: .dialog).clipShape(shape) }
            }
            .overlay(shape.strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
    }
}

