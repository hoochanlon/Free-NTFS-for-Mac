import SwiftUI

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
