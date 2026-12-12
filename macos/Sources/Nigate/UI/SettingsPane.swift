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
            guard let url = L10n.resource("flags/\(language.iconName).svg"),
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

struct SettingsPane: View {
    @EnvironmentObject private var model: AppModel

    /// 依赖 @Published fsKitControlPlane，避免只读 MountBackendPolicy 静态值导致 UI 不刷新。
    private var fsKitSelectable: Bool {
        _ = model.fsKitControlPlane
        return MountBackendPolicy.canUseFSKit()
    }

    var body: some View {
        Form {
            Section(L10n.t("settings.title")) {
                Toggle(L10n.t("settings.savePassword"), isOn: bind(\.savePassword))
                Text(L10n.t("settings.savePasswordDesc")).font(.callout).foregroundStyle(.secondary)
                Button(L10n.t("settings.deletePassword")) { [model] in
                    model.presentWindowConfirm(
                        title: L10n.t("settings.deletePasswordConfirm"),
                        symbol: "key.slash",
                        confirmTitle: L10n.t("dialog.confirm")
                    ) { [weak model] in
                        model?.deleteSavedPassword()
                    }
                }
                Picker(L10n.t("settings.mountBackend"), selection: mountBackendBinding) {
                    // 默认与产品主路径：ntfs-3g 兼容；FSKit 为可选增强。
                    Text(L10n.t("settings.ntfs3gCompatibilityBackend")).tag(NigateMountBackend.ntfs3gCompatibility)
                    Text(fsKitLabel).tag(NigateMountBackend.fsKit)
                }
                Text(L10n.t(fsKitSelectable ? "settings.mountBackendDesc" : "settings.mountBackendUnavailableDesc"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                if !fsKitSelectable, let diagnostic = model.fsKitControlPlane.diagnostic {
                    Text(L10n.fsKitDiagnosticText(diagnostic))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                Toggle(L10n.t("settings.preventSleep"), isOn: Binding(
                    get: { model.settings.preventSleep },
                    set: { value in
                        model.settings.preventSleep = value
                        if value { model.settings.keepAwake = false }
                        model.persist()
                    }
                ))
                .disabled(model.protectLocked)
                Text(L10n.t("settings.preventSleepDesc")).font(.callout).foregroundStyle(.secondary)
                Toggle(L10n.t("settings.autoStart"), isOn: bind(\.autoStart))
                Text(L10n.t("settings.autoStartDesc")).font(.callout).foregroundStyle(.secondary)
                Picker(L10n.t("settings.startupTab"), selection: bind(\.startupTab)) {
                    Text(L10n.t("tabs.dependencies")).tag(AppTab.dependencies)
                    Text(L10n.t("tabs.devices")).tag(AppTab.devices)
                    Text(L10n.t("tabs.help")).tag(AppTab.help)
                    Text(L10n.t("tabs.settings")).tag(AppTab.settings)
                }
                LabeledContent(L10n.t("settings.language")) {
                    LanguagePicker(selection: bind(\.language)).fixedSize()
                }
                Toggle(L10n.t("settings.confirmBatchActions"), isOn: bind(\.confirmBatchActions))
                Text(L10n.t("settings.confirmBatchActionsDesc")).font(.callout).foregroundStyle(.secondary)
                Toggle(L10n.t("settings.trayTransferPulse"), isOn: bind(\.trayTransferPulse))
                Text(L10n.t("settings.trayTransferPulseDesc")).font(.callout).foregroundStyle(.secondary)
                Toggle(L10n.t("settings.showButtonHints"), isOn: bind(\.showButtonHints))
                Text(L10n.t("settings.showButtonHintsDesc")).font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var fsKitLabel: String {
        let base = L10n.t("settings.fsKitBackend")
        return fsKitSelectable ? base : "\(base) — \(L10n.t("settings.fsKitBackendUnavailable"))"
    }

    /// 控制面未接通时禁止选回 FSKit，避免再次落入不可用状态。
    private var mountBackendBinding: Binding<NigateMountBackend> {
        Binding(
            get: { MountBackendPolicy.sanitize(model.settings.mountBackend) },
            set: { value in
                let next = MountBackendPolicy.sanitize(value)
                model.settings.mountBackend = next
                model.persist()
            }
        )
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
