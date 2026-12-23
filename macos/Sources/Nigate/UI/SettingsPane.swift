import SwiftUI
import NigateFSKitCore

@MainActor
extension AppLanguage {
    private var iconName: String {
        switch self {
        case .system: "earth"
        case .zhCN: "cn"
        case .zhTW: "tw"
        case .ja: "jp"
        case .ko: "kr"
        case .en: "us"
        case .de: "de"
        case .ru: "ru"
        case .uk: "ua"
        case .esMX: "mx"
        case .ptBR: "br"
        case .fr: "fr"
        }
    }

    private static let menuIcons: [AppLanguage: NSImage] = {
        var images: [AppLanguage: NSImage] = [:]
        for language in allCases {
            guard let url = L10n.resource("Flags/\(language.iconName).svg"),
                  let image = NSImage(contentsOf: url) else { continue }
            // 原生菜单按 NSImage 的逻辑尺寸排版，而非 SwiftUI 的 frame。
            image.size = NSSize(width: 16, height: 16)
            image.isTemplate = false
            images[language] = image
        }
        return images
    }()

    var menuIcon: NSImage? { Self.menuIcons[self] }
}

struct LanguagePicker: NSViewRepresentable {
    @Binding var selection: AppLanguage

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeNSView(context: Context) -> NSPopUpButton {
        // 让系统按上下空间选择展开方向，避免将当前语言固定在按钮位置。
        let button = NSPopUpButton(frame: .zero, pullsDown: true)
        button.isBordered = false
        button.imagePosition = .imageLeading
        // 下拉模式的首项仅用于收起时显示当前语言。
        button.addItem(withTitle: "")
        button.item(at: 0)?.isHidden = true
        for language in AppLanguage.allCases {
            button.addItem(withTitle: language.rawValue)
            button.lastItem?.image = language.menuIcon
            button.lastItem?.representedObject = language
        }
        context.coordinator.button = button
        button.menu?.delegate = context.coordinator
        button.target = context.coordinator
        button.action = #selector(Coordinator.selectLanguage(_:))
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.selection = $selection
        button.setAccessibilityLabel(L10n.t("settings.language"))
        for item in button.itemArray {
            guard let language = item.representedObject as? AppLanguage else { continue }
            let title = L10n.t("settings.languages.\(language.rawValue)")
            if item.title != title { item.title = title }
            item.state = language == selection ? .on : .off
            if language == selection {
                button.select(item)
                button.item(at: 0)?.title = title
                button.item(at: 0)?.image = item.image
            }
        }
        button.synchronizeTitleAndSelectedItem()
    }

    @MainActor
    final class Coordinator: NSObject, NSMenuDelegate {
        weak var button: NSPopUpButton?
        var selection: Binding<AppLanguage>

        init(selection: Binding<AppLanguage>) { self.selection = selection }

        func confinementRect(for menu: NSMenu, on screen: NSScreen?) -> NSRect {
            guard let window = button?.window else { return screen?.visibleFrame ?? .zero }
            // 每次展开时用当前窗口的屏幕坐标，兼容窗口移动和跨屏显示。
            let bounds = window.convertToScreen(window.contentLayoutRect).insetBy(dx: 8, dy: 8)
            guard let screen, bounds.intersects(screen.visibleFrame) else { return bounds }
            return bounds.intersection(screen.visibleFrame)
        }

        @objc func selectLanguage(_ sender: NSPopUpButton) {
            if let language = sender.selectedItem?.representedObject as? AppLanguage {
                selection.wrappedValue = language
            }
        }
    }
}

@MainActor
final class CommandLineToolUI: ObservableObject {
    enum Action: Equatable { case install, installAndRepair, repairAlias, repairLink, uninstall }

    let path = "/usr/local/bin/nigate"
    @Published private(set) var status: CommandLineTool.Status = .unavailable
    @Published private(set) var aliasStatus: LegacyNigateAlias.Status = .absent
    @Published private var isWorking = false
    private var didCheckFirstLaunch = false

    let sourceHelpCommand: String?

    init(isSwiftPM: Bool = NigateBuildConfig.isSwiftPM) {
        sourceHelpCommand = isSwiftPM ? SwiftPMCommand.helpCommand : nil
    }

    var statusLabel: String {
        switch status {
        case .unavailable:
            L10n.t(sourceHelpCommand == nil ? "settings.commandLineTool.unavailableStatus" : "settings.commandLineTool.sourceStatus")
        case .available: L10n.t("dependencies.missing")
        case .installed: L10n.t("dependencies.installed")
        case .stale: L10n.t("settings.commandLineTool.staleStatus")
        case .conflict: L10n.t("settings.commandLineTool.conflictStatus")
        }
    }

    var detail: String {
        switch status {
        case .available, .installed:
            L10n.t("settings.commandLineTool.description", ["command": "nigate", "help": "nigate --help"])
        case .stale: L10n.t("settings.commandLineTool.stale")
        case .conflict: L10n.t("settings.commandLineTool.conflict")
        case .unavailable:
            L10n.t(sourceHelpCommand == nil ? "settings.commandLineTool.unavailable" : "settings.commandLineTool.sourceDescription")
        }
    }

    var commandOrPath: String? {
        switch status {
        case .unavailable: sourceHelpCommand
        case .available: nil
        case .installed, .stale, .conflict: path
        }
    }

    var aliasNotice: String? {
        switch aliasStatus {
        case .absent: nil
        case .detected: L10n.t("settings.commandLineTool.aliasDetected")
        case .manual: L10n.t("settings.commandLineTool.aliasManual")
        }
    }

    var canPerformAction: Bool {
        !isWorking && (status == .available || status == .installed || status == .stale)
    }

    var installButton: (title: String, action: Action) {
        if aliasStatus == .detected {
            (L10n.t("settings.commandLineTool.installAndRepair"), .installAndRepair)
        } else {
            (L10n.t("settings.commandLineTool.install"), .install)
        }
    }

    func checkFirstLaunch(model: AppModel) {
        // 主窗口可以重建；跨启动的一次性判断由 CommandLineTool 负责。
        guard !NigateProfile.current.isFresh, !didCheckFirstLaunch, model.quitPhase == .idle else { return }
        didCheckFirstLaunch = true
        switch CommandLineTool().installOnFirstLaunch() {
        case .skipped:
            return
        case .installed:
            refresh()
        case .needsAuthorization:
            refresh()
            guard status == .available else { return }
            presentLinkConfirmation(installButton.action, model: model)
        }
    }

    func refresh() {
        guard !isWorking else { return }
        status = CommandLineTool().status()
        aliasStatus = status == .available || status == .installed ? LegacyNigateAlias().status() : .absent
    }

    func linkConfirmation(for action: Action, onConfirm: @escaping @MainActor () -> Void) -> WindowConfirm? {
        let title: String
        var message: String
        let button: String
        switch action {
        case .install, .installAndRepair:
            title = L10n.t("settings.commandLineTool.installTitle")
            message = L10n.t("settings.commandLineTool.installAuthorization")
            if action == .installAndRepair {
                message += "\n\n" + L10n.t("settings.commandLineTool.aliasDetected")
                button = L10n.t("settings.commandLineTool.installAndRepair")
            } else {
                if let aliasNotice { message += "\n\n" + aliasNotice }
                button = L10n.t("settings.commandLineTool.continueInstall")
            }
        case .repairLink:
            title = L10n.t("settings.commandLineTool.repairLink")
            message = L10n.t("settings.commandLineTool.repairAuthorization")
            button = title
        case .uninstall:
            title = L10n.t("settings.commandLineTool.title")
            message = L10n.t("settings.commandLineTool.uninstallConfirm")
            button = L10n.t("settings.commandLineTool.uninstall")
        case .repairAlias:
            return nil
        }
        let note = action == .uninstall ? L10n.t("settings.commandLineTool.uninstallAuthorization")
                                        : L10n.t("settings.commandLineTool.authorizationNote")
        return WindowConfirm(
            title: title, message: message, authorization: .init(path: path, note: note),
            symbol: "terminal", critical: action == .uninstall, confirmTitle: button, action: onConfirm
        )
    }

    private func presentLinkConfirmation(_ action: Action, model: AppModel) {
        guard model.quitPhase == .idle, model.windowConfirm == nil, model.passwordSheet == nil,
              model.renameDevice == nil, model.alert == nil, !model.aboutOpen, !model.supportOpen else { return }
        // 固定用户看到的操作；等待确认期间不因别名变化追加修复。
        let confirm = linkConfirmation(for: action) { [weak model] in
            guard let model else { return }
            self.run(action, model: model, confirmed: true)
        }
        if let confirm { model.presentWindowConfirm(confirm) }
    }

    func performAction(_ action: Action, model: AppModel) {
        guard canPerformAction else { return }
        if action == .uninstall {
            // 卸载始终需要确认，合并可能的系统授权提示，不重复弹窗。
            presentLinkConfirmation(action, model: model)
        } else {
            run(action, model: model, confirmed: false)
        }
    }

    private func run(_ action: Action, model: AppModel, confirmed: Bool) {
        guard canPerformAction, model.quitPhase == .idle else { return }
        let tool = CommandLineTool(allowAuthorization: confirmed)
        isWorking = true
        Task {
            var needsConfirmation = false
            defer {
                isWorking = false
                refresh()
                if needsConfirmation { presentLinkConfirmation(action, model: model) }
            }
            do {
                switch action {
                case .install, .installAndRepair:
                    try await tool.install()
                    if action == .installAndRepair && !Task.isCancelled {
                        repairAlias(model: model)
                    }
                case .repairAlias:
                    repairAlias(model: model)
                case .repairLink, .uninstall:
                    try await Task.detached(priority: .userInitiated) {
                        if action == .repairLink { try tool.repairLink() } else { try tool.uninstall() }
                    }.value
                }
            } catch is CommandLineTool.AuthorizationRequired {
                needsConfirmation = true
            } catch is CancellationError {
                return
            } catch {
                model.alert = AppAlert(
                    title: L10n.t("dialog.error"),
                    message: L10n.t(action == .uninstall ? "settings.commandLineTool.uninstallFailed" : "settings.commandLineTool.installFailed"),
                    kind: .error
                )
            }
        }
    }

    private func repairAlias(model: AppModel) {
        do {
            guard try LegacyNigateAlias().disable() else { return }
            model.alert = AppAlert(
                title: L10n.t("settings.commandLineTool.title"),
                message: L10n.t("settings.commandLineTool.aliasRepaired"),
                kind: .info
            )
        } catch {
            model.alert = AppAlert(
                title: L10n.t("settings.commandLineTool.aliasRepairFailed"),
                message: L10n.t("settings.commandLineTool.aliasManual"),
                kind: .error
            )
        }
    }
}

private struct CommandLineToolRow: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var tool: CommandLineToolUI

    var body: some View {
        LabeledContent {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(tool.statusLabel)
                    .font(.callout)
                    .foregroundStyle(tool.status == .stale || tool.status == .conflict ? Color.orange : Color.secondary)
                if let command = tool.sourceHelpCommand {
                    CopyCommandButton(command: command)
                } else {
                    actions.disabled(!tool.canPerformAction)
                }
            }
            .fixedSize()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.t("settings.commandLineTool.title"))
                Text(tool.detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                if let commandOrPath = tool.commandOrPath {
                    Text(verbatim: commandOrPath)
                        .font(.system(.callout, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                if let notice = tool.aliasNotice {
                    Text(notice).font(.callout)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var actions: some View {
        if tool.status == .available {
            let button = tool.installButton
            Button(button.title) { tool.performAction(button.action, model: model) }
                .modifier(WindowActionChrome())
        } else if tool.status == .stale {
            Button(L10n.t("settings.commandLineTool.repairLink")) { tool.performAction(.repairLink, model: model) }
                .modifier(WindowActionChrome())
        } else if tool.status == .installed {
            VStack(alignment: .trailing) {
                if tool.aliasStatus == .detected {
                    Button(L10n.t("settings.commandLineTool.repairAlias")) { tool.performAction(.repairAlias, model: model) }
                        .modifier(WindowActionChrome())
                }
                Button(L10n.t("settings.commandLineTool.uninstall")) {
                    tool.performAction(.uninstall, model: model)
                }
                .modifier(WindowActionChrome())
            }
        }
    }
}

struct ExperimentalOptionState {
    let canSelect: Bool
    let note: String

    // 只在两项功能都受当前构建限制时显示共同说明。扩展停用、系统不支持等另有提示。
    static func showsDeveloperIDNote(status: MountAuthorization.Status, issue: MountAuthorization.InstallationIssue?,
                                     fsKit: NigateFSKitControlPlaneState) -> Bool {
        guard status == .unavailable, issue == .sourceBuild || issue == .signing,
              fsKit.hasModuleEntitlement != true else { return false }
        switch fsKit.diagnostic {
        case .extensionNotBundled, .extensionNotRegistered, .moduleEntitlementMissing:
            return true
        default:
            return false
        }
    }

    static func mountBackend(available: Bool, diagnostic: NigateFSKitControlPlaneDiagnostic?,
                             authorization: MountAuthorizationMode, showSigningNote: Bool = false) -> Self {
        if !available {
            if showSigningNote {
                return Self(canSelect: false, note: L10n.t("settings.mountBackendSummary"))
            }
            let diagnostic = diagnostic ?? .controlPlaneUnavailable
            let note: String
            switch diagnostic {
            case .extensionNotRegistered: note = L10n.t("settings.fsKitNotRegistered")
            case .extensionDisabled: note = L10n.t("settings.fsKitDisabled")
            case .moduleEntitlementMissing: note = L10n.t("settings.fsKitSigningUnavailable")
            case .moduleSignatureUnverified: note = L10n.t("settings.fsKitUnverified")
            case .controlPlaneUnavailable: note = L10n.t("settings.mountBackendUnavailableDesc")
            case .extensionNotBundled, .unsupportedSystem: note = L10n.fsKitDiagnosticText(diagnostic)
            }
            return Self(canSelect: false, note: note)
        }
        if authorization == .system {
            return Self(canSelect: false, note: L10n.t("settings.fsKitRequiresPassword"))
        }
        return Self(canSelect: true, note: L10n.t("settings.mountBackendDesc"))
    }

    static func authorization(mode: MountAuthorizationMode, backend: NigateMountBackend,
                              status: MountAuthorization.Status, issue: MountAuthorization.InstallationIssue?,
                              showSigningNote: Bool = false) -> Self {
        // 未安装或等待批准时，仍可通过选择系统授权进入安装和批准流程。
        let reason: String?
        if status == .unavailable {
            reason = L10n.t("settings.authorization.\((issue ?? .unverified).rawValue)")
        } else if backend == .fsKit {
            reason = L10n.t("settings.authorization.requiresNTFS3G")
        } else {
            reason = nil
        }
        if mode == .password {
            let password = L10n.t("settings.authorization.passwordNote")
            let note = showSigningNote ? nil : reason.map { L10n.t("settings.noteWithReason", ["note": password, "reason": $0]) }
            return Self(canSelect: reason == nil, note: note ?? password)
        }
        let note = status == .enabled ? L10n.t("settings.authorization.systemNote") : L10n.systemAuthorizationUnavailable
        return Self(canSelect: reason == nil, note: reason ?? note)
    }
}

private struct AuthorizationModeRow: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var authorization: MountAuthorization
    let showSigningNote: Bool

    var body: some View {
        let state = ExperimentalOptionState.authorization(
            mode: model.settings.authorizationMode, backend: model.settings.mountBackend,
            status: authorization.status, issue: authorization.installationIssue, showSigningNote: showSigningNote
        )
        LabeledContent {
            AuthorizationModePicker(
                selection: model.settings.authorizationMode,
                canSelectSystem: state.canSelect,
                select: model.selectAuthorization
            )
            .fixedSize()
            .disabled(!model.canChangeAuthorization)
        } label: {
            ExperimentalSettingLabel(title: L10n.t("settings.authorization.title"), note: state.note)
        }
    }
}

struct AuthorizationModePicker: View {
    let selection: MountAuthorizationMode
    let canSelectSystem: Bool
    let select: (MountAuthorizationMode) -> Void

    var body: some View {
        ExperimentalOptionPicker(
            label: L10n.t("settings.authorization.title"),
            standardTitle: L10n.t("settings.authorization.password"),
            experimentalTitle: L10n.t("settings.authorization.system"),
            isExperimental: selection == .system,
            canSelectExperimental: canSelectSystem
        ) { select($0 ? .system : .password) }
    }
}

private struct SystemAuthorizationRows: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var authorization: MountAuthorization

    var body: some View {
        Toggle(isOn: Binding(get: { model.settings.keepAuthorization }, set: { value in
            guard model.canChangeAuthorization else { return }
            model.settings.keepAuthorization = value
            model.persist()
        })) {
            Text(L10n.t("settings.authorization.keep"))
            Text(L10n.t("settings.authorization.keepNote"))
        }
        .disabled(!model.canChangeAuthorization)
        LabeledContent(L10n.t("settings.authorization.current")) {
            HStack(spacing: 8) {
                Text(L10n.t(authorization.active ? "settings.authorization.active" : "settings.authorization.inactive"))
                    .foregroundStyle(.secondary)
                Button(L10n.t("settings.authorization.revoke")) { authorization.revoke() }
                    .modifier(WindowActionChrome())
                    .disabled(!authorization.active || !model.canChangeAuthorization)
            }
        }
    }
}

private struct ExperimentalSettingLabel: View {
    let title: String
    let note: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(note)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct ExperimentalBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    static let flask: NSImage? = {
        let image = L10n.resource("Icons/lab.svg").flatMap { NSImage(contentsOf: $0) }
            ?? NSImage(systemSymbolName: "flask.fill", accessibilityDescription: nil)
        image?.size = NSSize(width: 16, height: 16)
        image?.isTemplate = true
        return image
    }()

    var body: some View {
        if let flask = Self.flask {
            Image(nsImage: flask)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 15, height: 15)
                .padding(3)
                .foregroundStyle(colorScheme == .dark ? Color(red: 1, green: 0.74, blue: 0.39)
                                                      : Color(red: 0.60, green: 0.27, blue: 0.02))
                .background(Color.orange.opacity(0.15), in: Circle())
                .accessibilityHidden(true)
        }
    }
}

struct ExperimentalNote: View {
    let source: String

    var body: some View {
        let text = (try? AttributedString(markdown: source)) ?? AttributedString(source)
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.blue)
                .accessibilityHidden(true)
            Text(text)
                .foregroundStyle(.secondary)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.callout.weight(.regular))
        .textCase(nil)
        .multilineTextAlignment(.leading)
        .padding(.leading, 10)
        .padding(.vertical, 2)
        .overlay(alignment: .leading) {
            Capsule().fill(.blue).frame(width: 3).accessibilityHidden(true)
        }
    }
}

struct MountBackendPicker: View {
    let selection: NigateMountBackend
    let canSelectFSKit: Bool
    let select: (NigateMountBackend) -> Void

    var body: some View {
        ExperimentalOptionPicker(
            label: L10n.t("settings.mountBackend"),
            standardTitle: L10n.t("settings.ntfs3gCompatibilityBackend"),
            experimentalTitle: L10n.t("settings.fsKitBackend"),
            isExperimental: selection == .fsKit,
            canSelectExperimental: canSelectFSKit
        ) { select($0 ? .fsKit : .ntfs3gCompatibility) }
    }
}

private struct ExperimentalOptionPicker: NSViewRepresentable {
    let label: String
    let standardTitle: String
    let experimentalTitle: String
    let isExperimental: Bool
    let canSelectExperimental: Bool
    let select: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: true)
        button.autoenablesItems = false
        button.menu?.showsStateColumn = true
        button.imagePosition = .imageLeading
        // 首项仅在收起时显示，菜单中的烧瓶和勾选共用状态列。
        button.addItem(withTitle: "")
        button.item(at: 0)?.isHidden = true
        button.addItem(withTitle: standardTitle)
        button.addItem(withTitle: experimentalTitle)
        button.lastItem?.offStateImage = ExperimentalBadge.flask
        button.target = context.coordinator
        button.action = #selector(Coordinator.choose(_:))
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        guard let header = button.item(at: 0), let standard = button.item(at: 1),
              let experimental = button.item(at: 2) else { return }
        context.coordinator.select = select
        button.isEnabled = context.environment.isEnabled
        button.setAccessibilityLabel(label)
        standard.title = standardTitle
        experimental.title = canSelectExperimental ? experimentalTitle
            : L10n.t("settings.unavailableOption", ["name": experimentalTitle])
        experimental.isEnabled = canSelectExperimental
        standard.state = isExperimental ? .off : .on
        experimental.state = isExperimental ? .on : .off
        let current = isExperimental ? experimental : standard
        button.select(current)
        header.title = current.title
        header.image = isExperimental ? ExperimentalBadge.flask : nil
        button.synchronizeTitleAndSelectedItem()
    }

    @MainActor
    final class Coordinator: NSObject {
        var select: ((Bool) -> Void)?

        @objc func choose(_ sender: NSPopUpButton) {
            guard sender.isEnabled, let item = sender.selectedItem, !item.isHidden, item.isEnabled else { return }
            // 系统授权可能还需确认，选择请求本身不代表模式已切换。
            sender.select(sender.itemArray.first { $0.state == .on })
            select?(item === sender.lastItem)
        }
    }
}

private struct AuthorizationHelperRow: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var authorization: MountAuthorization
    let showSigningNote: Bool

    private var note: String {
        switch authorization.status {
        case .unavailable where !showSigningNote:
            return L10n.t("settings.authorization.unavailableNote")
        case .enabled where model.settings.authorizationMode == .system:
            return L10n.t("settings.authorization.switchFirst")
        default: return L10n.t("settings.authorization.helperNote")
        }
    }

    var body: some View {
        LabeledContent {
            HStack(spacing: 8) {
                let status = authorization.status
                Text(L10n.t(status == .broken ? "dialog.error" : "settings.authorization.\(status.rawValue)"))
                    .font(.callout)
                    .foregroundStyle(status == .broken || status == .pending ? Color.orange : Color.secondary)
                if status != .unavailable {
                    Button(actionTitle) { perform() }
                        .modifier(WindowActionChrome())
                        .disabled(!model.canChangeAuthorization || (status == .enabled && model.settings.authorizationMode == .system))
                }
            }
            .fixedSize()
        } label: {
            ExperimentalSettingLabel(title: L10n.t("settings.authorization.helper"), note: note)
        }
        .task { await authorization.refresh() }
    }

    private var actionTitle: String {
        switch authorization.status {
        case .enabled: L10n.t("settings.authorization.remove")
        case .pending: L10n.t("settings.authorization.open")
        case .broken: L10n.t("devices.repair")
        case .missing, .unavailable: L10n.t("settings.authorization.install")
        }
    }

    private func perform() {
        guard model.canChangeAuthorization, authorization.status != .unavailable else { return }
        if authorization.status == .pending {
            authorization.openApprovalSettings()
            return
        }
        let install = authorization.status != .enabled
        model.presentWindowConfirm(
            title: L10n.t("settings.authorization.helper"),
            message: L10n.t(install ? "settings.authorization.helperNote" : "settings.authorization.removeNote"),
            symbol: "lock.shield", confirmTitle: actionTitle
        ) { [weak model] in
            model?.manageMountHelper(install: install)
        }
    }
}

struct SettingsPane: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var tool: CommandLineToolUI

    var body: some View {
        settingsForm
            // 重新激活时检查在终端中改动的链接和旧别名。
            .onAppear { tool.refresh() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                tool.refresh()
            }
    }

    private var settingsForm: some View {
        let rowBackground: Color? = model.activeSkinID == nil ? nil : WindowCardBackground.skinFill
        return Form {
            Section(L10n.t("settings.general")) {
                LabeledContent(L10n.t("settings.language")) {
                    LanguagePicker(selection: bind(\.language)).fixedSize()
                }
                Toggle(L10n.t("settings.autoStart"), isOn: bind(\.autoStart))
                Picker(L10n.t("settings.startupTab"), selection: $model.startupTab) {
                    Text(L10n.t("tabs.dependencies")).tag(AppTab.dependencies)
                    Text(L10n.t("tabs.devices")).tag(AppTab.devices)
                    if model.hasGuide {
                        Text(L10n.t("tabs.help")).tag(AppTab.help)
                    }
                    Text(L10n.t("tabs.settings")).tag(AppTab.settings)
                }
            }
            .listRowBackground(rowBackground)
            Section(L10n.t("settings.statusAndHints")) {
                Toggle(isOn: bind(\.dynamicIslandHints)) {
                    Text(L10n.t("settings.dynamicIslandHints"))
                    Text(L10n.t("settings.dynamicIslandHintsDesc"))
                }
                Toggle(isOn: bind(\.dynamicIslandCancellationHints)) {
                    Text(L10n.t("settings.dynamicIslandCancellationHints"))
                    Text(L10n.t("settings.dynamicIslandCancellationHintsDesc"))
                }
                .padding(.leading, 16)
                .disabled(!model.settings.dynamicIslandHints)
                Toggle(isOn: bind(\.trayOperationRing)) {
                    Text(L10n.t("settings.operationProgressRing"))
                    Text(L10n.t("settings.operationProgressRingDesc"))
                }
                Toggle(isOn: bind(\.trayActivityPulse)) {
                    Text(L10n.t("settings.dynamicStatusIndicator"))
                    Text(L10n.t("settings.dynamicStatusIndicatorDesc"))
                }
                protectInteractionRow
            }
            .listRowBackground(rowBackground)
            Section(L10n.t("settings.operationsAndSafety")) {
                if model.settings.authorizationMode == .password {
                    passwordRows
                } else {
                    SystemAuthorizationRows(authorization: model.mountAuthorization)
                }
                Toggle(isOn: bind(\.confirmBatchActions)) {
                    Text(L10n.t("settings.confirmBatchActions"))
                    Text(L10n.t("settings.confirmBatchActionsDesc"))
                }
                Toggle(isOn: bind(\.confirmEject)) {
                    Text(L10n.t("settings.confirmEject"))
                    Text(L10n.t("settings.confirmEjectDesc"))
                }
                sleepModeRow
                Toggle(isOn: Binding(
                    get: { model.protectLocked },
                    set: { locked in
                        if locked != model.protectLocked { model.toggleProtect() }
                    }
                )) {
                    Text(L10n.t("app.protect"))
                    Text(L10n.t("settings.protectDesc"))
                }
                Toggle(isOn: $model.restoreStatusLock) {
                    Text(L10n.t("settings.restoreStatusLock"))
                    Text(L10n.t("settings.restoreStatusLockDesc"))
                }
                .padding(.leading, 16)
                .disabled(!model.protectLocked)
                CommandLineToolRow()
            }
            .listRowBackground(rowBackground)
            ExperimentalSettingsSection(authorization: model.mountAuthorization)
                .listRowBackground(rowBackground)
        }
        .formStyle(.grouped)
        .scrollContentBackground(model.activeSkinID != nil ? .hidden : .automatic)
        .contentMargins(.bottom, 40, for: .scrollContent)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private var passwordRows: some View {
        LabeledContent {
            PasswordRetentionPicker(selection: Binding(
                get: { model.settings.passwordRetention },
                set: { model.selectPasswordRetention($0) }
            ))
            .disabled(!model.canChangeAuthorization)
        } label: {
            Text(L10n.t("settings.passwordRetention"))
            Text(model.settings.passwordRetention.detail)
        }
        .task(id: model.settings.passwordRetention) { await model.refreshPasswordPresence() }
        LabeledContent(L10n.t("settings.currentPassword")) {
            Button(L10n.t("settings.deletePassword")) { [model] in
                model.presentWindowConfirm(
                    title: L10n.t("settings.deletePasswordConfirm"),
                    symbol: "key.slash",
                    confirmTitle: L10n.t("dialog.confirm")
                ) { [weak model] in
                    model?.deleteSavedPassword()
                }
            }
            .modifier(WindowActionChrome())
            .controlSize(.large)
            .disabled(!model.hasRememberedPassword || !model.canChangeAuthorization)
        }
    }

    private var protectInteractionRow: some View {
        let title = L10n.t("settings.protectGesture")
        let swipe = model.settings.protectInteractionMode == .swipe
        return LabeledContent {
            Picker(title, selection: bind(\.protectInteractionMode)) {
                Text(L10n.t("settings.protectLongPress")).tag(ProtectInteractionMode.longPress)
                Text(L10n.t("settings.protectSwipe")).tag(ProtectInteractionMode.swipe)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .fixedSize()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(L10n.t(swipe ? "settings.protectSwipeDesc" : "settings.protectLongPressDesc"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var sleepModeRow: some View {
        let title = Text(L10n.t("settings.sleepMode"))
        let picker = Picker(selection: $model.sleepMode) {
            ForEach([SleepMode.off, .smart, .always], id: \.self) { mode in
                Text(SleepChrome.title(mode)).tag(mode)
            }
        } label: { title }
        .labelsHidden()

        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                (model.protectLocked ? Text("\(title) \(Image(systemName: "lock.fill"))") : title)
                    .fixedSize()
                Spacer(minLength: 12)
                ViewThatFits(in: .horizontal) {
                    picker.pickerStyle(.segmented).fixedSize()
                    picker.pickerStyle(.menu)
                }
                .disabled(model.protectLocked)
            }
            Text(sleepModeDescription)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var sleepModeDescription: String {
        if model.protectLocked { return L10n.t("settings.preventSleepLockedDesc") }
        switch model.sleepMode {
        case .off: return L10n.t("settings.preventSleepOffDesc")
        case .smart: return L10n.t("settings.preventSleepSmartDesc")
        case .always: return L10n.t("settings.preventSleepAlwaysDesc")
        }
    }

    private func bind<T>(_ keyPath: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(
            get: { model.settings[keyPath: keyPath] },
            set: { value in
                model.settings[keyPath: keyPath] = value
                model.persist()
            }
        )
    }
}

private struct ExperimentalSettingsSection: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var authorization: MountAuthorization

    var body: some View {
        let plane = model.fsKitControlPlane
        let showSigningNote = ExperimentalOptionState.showsDeveloperIDNote(
            status: authorization.status, issue: authorization.installationIssue, fsKit: plane
        )
        Section {
            mountBackendRow(plane: plane, showSigningNote: showSigningNote)
                .disabled(!model.canChangeAuthorization)
            AuthorizationModeRow(authorization: authorization, showSigningNote: showSigningNote)
            AuthorizationHelperRow(authorization: authorization, showSigningNote: showSigningNote)
        } header: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text(L10n.t("settings.experimental"))
                    ExperimentalBadge()
                }
                if showSigningNote {
                    ExperimentalNote(source: L10n.t("settings.developerIDNote"))
                }
            }
        }
    }

    private func mountBackendRow(plane: NigateFSKitControlPlaneState, showSigningNote: Bool) -> some View {
        let state = ExperimentalOptionState.mountBackend(
            available: MountBackendPolicy.canUseFSKit(isFSKitControlPlaneAvailable: plane.isControlPlaneAvailable),
            diagnostic: plane.diagnostic, authorization: model.settings.authorizationMode,
            showSigningNote: showSigningNote
        )
        return LabeledContent {
            MountBackendPicker(
                selection: model.settings.mountBackend,
                canSelectFSKit: state.canSelect,
                select: model.selectMountBackend
            )
            .fixedSize()
        } label: {
            ExperimentalSettingLabel(title: L10n.t("settings.mountBackend"), note: state.note)
        }
    }
}
