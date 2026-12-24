import AppKit
import Quartz
import SwiftUI

/// 不直接用 URL 作为预览项：Quick Look 会把它的最后一段路径作为标题。
final class HelpImagePreviewSource: NSObject, QLPreviewPanelDataSource {
    static let hiddenTitle = "\u{00A0}"

    private final class Item: NSObject, QLPreviewItem {
        let previewItemURL: URL?
        // 提供非空的空白标题，避免系统回退到文件名。
        var previewItemTitle: String? { HelpImagePreviewSource.hiddenTitle }

        init(_ url: URL) {
            previewItemURL = url
        }
    }

    private let items: [Item]
    let initialIndex: Int

    init?(_ selected: URL, in urls: [URL]) {
        guard let index = urls.firstIndex(of: selected) else { return nil }
        items = urls.map(Item.init)
        initialIndex = index
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        items.count
    }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        items.indices.contains(index) ? items[index] : nil
    }
}

/// 用所在窗口的响应链接管系统快速查看面板，只在用户点击时发起一次预览。
struct HelpImagePreview: NSViewRepresentable {
    @Binding var selection: URL?
    let urls: [URL]

    func makeNSView(context: Context) -> Host { Host() }

    func updateNSView(_ view: Host, context: Context) {
        guard let selected = selection else { return }
        // 等 SwiftUI 更新结束后再消费请求，关闭后可以再次点击同一张图。
        DispatchQueue.main.async { [weak view] in
            guard selection == selected else { return }
            selection = nil
            if let source = HelpImagePreviewSource(selected, in: urls) {
                view?.present(source)
            }
        }
    }

    static func dismantleNSView(_ view: Host, coordinator: ()) {
        view.dismiss()
    }

    final class Host: NSView {
        private var source: HelpImagePreviewSource?
        private weak var panel: QLPreviewPanel?
        private weak var previousResponder: NSResponder?

        override var acceptsFirstResponder: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func present(_ source: HelpImagePreviewSource) {
            guard let window, let panel = QLPreviewPanel.shared() else { return }
            let previous = window.firstResponder
            guard window.makeFirstResponder(self) else { return }
            if previous !== self { previousResponder = previous }

            if self.panel === panel {
                // 面板未关闭时再次点图，Quick Look 不会重复调用 begin。
                show(source, in: panel)
            } else {
                self.source = source
                panel.updateController()
            }
            panel.makeKeyAndOrderFront(nil)
        }

        private func show(_ source: HelpImagePreviewSource, in panel: QLPreviewPanel) {
            // Quick Look 不持有数据源，替换后再释放旧的数据源。
            panel.dataSource = source
            self.source = source
            panel.reloadData()
            panel.currentPreviewItemIndex = source.initialIndex
        }

        // 这些 NSObject 回调由 AppKit 在主线程同步调用。
        override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool {
            MainActor.assumeIsolated { source != nil }
        }

        override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
            MainActor.assumeIsolated {
                guard let source else { return }
                self.panel = panel
                show(source, in: panel)
            }
        }

        override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
            MainActor.assumeIsolated {
                panel.dataSource = nil
                self.panel = nil
                source = nil
                if let window, window.firstResponder === self {
                    window.makeFirstResponder(previousResponder)
                }
                previousResponder = nil
            }
        }

        func dismiss() {
            guard let panel else { return }
            panel.orderOut(nil)
            // 视图被移出响应链时，确保面板不会继续引用即将销毁的数据源。
            if self.panel === panel {
                panel.dataSource = nil
                source = nil
                panel.updateController()
            }
        }
    }
}
