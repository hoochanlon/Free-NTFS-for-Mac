import SwiftUI

extension PasswordRetention {
    private var labelKey: String {
        switch self {
        case .session: "settings.passwordSession"
        case .permanent: "settings.passwordPermanent"
        }
    }

    var title: String { L10n.t(labelKey) }
    var shortTitle: String { L10n.t(labelKey + "Short") }
    var detail: String { L10n.t(labelKey + "Desc") }
}

struct PasswordRetentionPicker: View {
    @Binding var selection: PasswordRetention

    var body: some View {
        let modes = PasswordRetention.available(isFresh: NigateProfile.current.isFresh)
        if modes.count == 1 {
            Text(selection.shortTitle)
        } else {
            let picker = Picker(L10n.t("settings.passwordRetention"), selection: $selection) {
                ForEach(modes, id: \.self) { mode in
                    Text(mode.shortTitle)
                        .accessibilityLabel(Text(mode.title))
                        .tag(mode)
                }
            }
            .labelsHidden()

            ViewThatFits(in: .horizontal) {
                picker.pickerStyle(.segmented).fixedSize()
                picker.pickerStyle(.menu).fixedSize()
            }
        }
    }
}

struct PasswordSheet: View {
    @EnvironmentObject private var model: AppModel
    let state: PasswordSheetState
    @State private var password = ""
    @State private var visible = false
    @State private var remember: Bool
    @State private var retention: PasswordRetention

    init(state: PasswordSheetState) {
        self.state = state
        _remember = State(initialValue: state.remember)
        _retention = State(initialValue: state.retention)
    }

    @ViewBuilder
    private var rememberControls: some View {
        Toggle(L10n.t("messages.passwordDialog.savePassword"), isOn: $remember)
            .toggleStyle(.checkbox)
        if remember {
            PasswordRetentionPicker(selection: $retention)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let prompt = L10n.t("messages.passwordDialog.prompt")
            DialogHeader(title: state.title, message: prompt)
            HStack {
                Group {
                    if visible {
                        TextField("", text: $password)
                    } else {
                        SecureField("", text: $password)
                    }
                }
                .accessibilityLabel(prompt)
                .modifier(SheetTextFieldChrome())
                let showTitle = L10n.t("messages.passwordDialog.showPassword")
                let hideTitle = L10n.t("messages.passwordDialog.hidePassword")
                Button {
                    visible.toggle()
                } label: {
                    // 按较宽的本地化标题预留空间，切换时不改变输入框宽度。
                    ZStack {
                        Text(showTitle).opacity(visible ? 0 : 1)
                        Text(hideTitle).opacity(visible ? 1 : 0)
                    }
                }
                .controlSize(.large)
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel(visible ? hideTitle : showTitle)
            }
            VStack(alignment: .leading, spacing: 4) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { rememberControls }
                    VStack(alignment: .leading, spacing: 4) { rememberControls }
                }
                Text(remember ? retention.detail : L10n.t("messages.passwordDialog.onlyThisTime"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .disabled(model.passwordValidationInProgress)
            HStack {
                Spacer()
                Button(L10n.t("messages.passwordDialog.cancel")) { model.cancelPassword(for: state.id) }
                    .keyboardShortcut(.cancelAction)
                    .disabled(model.passwordValidationInProgress)
                Button(L10n.t("messages.passwordDialog.confirm")) {
                    model.submitPassword(password, remember: remember, retention: retention)
                    password = ""
                    visible = false
                }
                .disabled(model.passwordValidationInProgress)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(20)
        .frame(width: 420)
    }
}
