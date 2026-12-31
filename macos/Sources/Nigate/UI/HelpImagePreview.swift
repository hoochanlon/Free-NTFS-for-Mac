import AppKit
import AVFoundation
import Quartz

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

struct HelpPreviewImage: Identifiable {
    let id: Int
    let url: URL
    let image: NSImage
    var previewNote: String? = nil
    var ratio: CGFloat { image.size.width / image.size.height }
}

/// 普通点击直接显示手册已经加载的图。仅在用户主动点“快速查看”时启动系统面板。
final class HelpImagePreview: NSPanel {
    /// 每个手册只准备一个空窗口，避免在第一次点击时创建标题栏和控件。
    @MainActor final class Presenter {
        weak var host: NSView?
        private var panel: HelpImagePreview?

        func prepare() {
            if panel == nil { panel = HelpImagePreview() }
        }

        func present(_ image: HelpPreviewImage, in images: [HelpPreviewImage]) {
            guard let owner = host?.window else { return }
            prepare()
            panel?.present(image, in: images, for: owner)
        }

        func dismiss() {
            panel?.close()
            panel = nil
        }
    }

    private var images: [HelpPreviewImage] = []
    private var index = 0
    private var current: HelpPreviewImage? { images.indices.contains(index) ? images[index] : nil }
    private var source: HelpImagePreviewSource?
    private weak var quickLook: QLPreviewPanel?
    private let canvas = Canvas()
    private let previous = NSButton()
    private let next = NSButton()

    private func present(_ image: HelpPreviewImage, in images: [HelpPreviewImage], for owner: NSWindow) {
        guard let index = images.firstIndex(where: { $0.id == image.id }), owner !== self else { return }
        if isVisible { close() }
        self.images = images
        select(index)
        let visible = (owner.screen ?? NSScreen.main)?.visibleFrame ?? owner.frame
        let size = image.image.size
        // 高分辨率图片按屏幕可视区域的 75% 和固定上限缩放，避免预览窗口初始占满屏幕。
        let maxSize = NSSize(width: min(visible.width * 0.75, 1100),
                             height: min(visible.height * 0.75, 760))
        let scale = min(maxSize.width / size.width, maxSize.height / size.height, 1)
        let minWidth = min(contentMinSize.width, maxSize.width)
        let minHeight = min(contentMinSize.height, maxSize.height)
        setContentSize(NSSize(width: min(max(minWidth, size.width * scale), maxSize.width),
                              height: min(max(minHeight, size.height * scale), maxSize.height)))
        setFrameOrigin(NSPoint(x: visible.midX - frame.width / 2, y: visible.midY - frame.height / 2))
        owner.addChildWindow(self, ordered: .above)
        makeKeyAndOrderFront(nil)
    }

    private init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 520, height: 360),
                   styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        animationBehavior = .none
        titleVisibility = .hidden
        contentMinSize = NSSize(width: 420, height: 160)
        contentView = canvas
        installControls()
    }

    override var canBecomeMain: Bool { true }

    private func installControls() {
        func add(_ buttons: [NSButton], at edge: NSLayoutConstraint.Attribute) {
            let stack = NSStackView(views: buttons)
            stack.spacing = 6
            stack.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 8)
            stack.setFrameSize(stack.fittingSize)
            let accessory = NSTitlebarAccessoryViewController()
            accessory.layoutAttribute = edge
            accessory.view = stack
            addTitlebarAccessoryViewController(accessory)
        }
        func configure(_ button: NSButton, image: NSImage?, action: Selector) {
            button.image = image
            button.imagePosition = .imageOnly
            button.bezelStyle = .texturedRounded
            button.target = self
            button.action = action
            button.setAccessibilityLabel(image?.accessibilityDescription)
        }
        configure(previous, image: NSImage(systemSymbolName: "chevron.left", accessibilityDescription: L10n.t("help.previousImage")), action: #selector(goBack))
        configure(next, image: NSImage(systemSymbolName: "chevron.right", accessibilityDescription: L10n.t("help.nextImage")), action: #selector(goForward))
        add([previous, next], at: .left)
        let look = NSButton()
        configure(look, image: NSImage(named: NSImage.quickLookTemplateName), action: #selector(showQuickLook))
        let share = NSButton()
        configure(share, image: NSImage(named: NSImage.shareTemplateName), action: #selector(shareImage))
        let open = NSButton(title: L10n.t("help.openInPreview"), target: self, action: #selector(openImage))
        open.bezelStyle = .texturedRounded
        add([look, share, open], at: .right)
    }

    private func select(_ position: Int) {
        guard images.indices.contains(position) else { return }
        index = position
        previous.isEnabled = index > 0
        next.isEnabled = index < images.count - 1
        canvas.show(images[index])
    }

    @objc private func goBack() { select(index - 1) }
    @objc private func goForward() { select(index + 1) }

    override func keyDown(with event: NSEvent) {
        switch event.specialKey {
        case .leftArrow: goBack()
        case .rightArrow: goForward()
        default:
            if event.charactersIgnoringModifiers == " " || event.charactersIgnoringModifiers == "\u{1b}" { close() }
            else { super.keyDown(with: event) }
        }
    }

    @objc private func shareImage(_ button: NSButton) {
        guard let current else { return }
        NSSharingServicePicker(items: [current.url]).show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    @objc private func openImage() {
        guard let current else { return }
        let workspace = NSWorkspace.shared
        if let app = workspace.urlForApplication(withBundleIdentifier: "com.apple.Preview") {
            workspace.open([current.url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
        } else {
            workspace.open(current.url)
        }
    }

    @objc private func showQuickLook() {
        guard let current, let panel = QLPreviewPanel.shared(),
              let source = HelpImagePreviewSource(current.url, in: images.map(\.url)) else { return }
        if quickLook === panel {
            panel.makeKeyAndOrderFront(nil)
            return
        }
        self.source = source
        panel.updateController()
        panel.makeKeyAndOrderFront(nil)
    }

    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool {
        MainActor.assumeIsolated { source != nil }
    }

    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        MainActor.assumeIsolated {
            guard let source else { return }
            quickLook = panel
            panel.dataSource = source
            panel.reloadData()
            panel.currentPreviewItemIndex = source.initialIndex
        }
    }

    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        MainActor.assumeIsolated {
            select(panel.currentPreviewItemIndex)
            panel.dataSource = nil
            quickLook = nil
            source = nil
        }
    }

    override func close() {
        quickLook?.orderOut(nil)
        if let quickLook {
            quickLook.dataSource = nil
            source = nil
            quickLook.updateController()
        }
        canvas.show(nil)
        images.removeAll()
        parent?.removeChildWindow(self)
        super.close()
    }

    // 批注是独立于原图的字幕层，不截获触控板事件，也不影响分享和系统快速查看。
    private final class PreviewNote: NSView {
        let label = NSTextField(wrappingLabelWithString: "")

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            layer?.backgroundColor = NSColor.black.withAlphaComponent(0.65).cgColor
            layer?.cornerRadius = 8
            label.alignment = .center
            label.textColor = .white
            label.maximumNumberOfLines = 0
            addSubview(label)
            isHidden = true
        }

        required init?(coder: NSCoder) { nil }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func place(in image: NSRect) {
            guard !image.isEmpty else { isHidden = true; return }
            let width = floor(min(800, image.width * 0.89))
            // 放大后可能平移到留白，仅剩一小条画面时不在画面外绘制批注。
            guard width > 24 else { isHidden = true; return }
            let fontSize = min(17, max(13, floor(image.width / 50)))
            if label.font?.pointSize != fontSize {
                label.font = .systemFont(ofSize: fontSize, weight: .medium)
            }
            let textBounds = NSRect(x: 0, y: 0, width: width - 24, height: .greatestFiniteMagnitude)
            let height = ceil(label.cell?.cellSize(forBounds: textBounds).height ?? 0) + 12
            let gap = min(16, floor(image.height * 0.03))
            guard height + gap <= image.height else { isHidden = true; return }
            let y = superview?.isFlipped == true ? image.maxY - height - gap : image.minY + gap
            frame = NSRect(x: round(image.midX - width / 2), y: round(y), width: width, height: height)
            label.frame = bounds.insetBy(dx: 12, dy: 6)
            isHidden = false
        }
    }

    private final class Canvas: NSScrollView {
        private let picture = NSImageView()
        private let note = PreviewNote()
        private var swipeTravel: CGPoint?

        func show(_ item: HelpPreviewImage?) {
            magnification = 1
            picture.image = item?.image
            note.label.stringValue = item?.previewNote ?? ""
            note.isHidden = note.label.stringValue.isEmpty
            needsLayout = true
        }

        // 放大后保留 NSScrollView 的双指平移，移到图片边缘也不翻页。
        private var pagingPanel: HelpImagePreview? {
            guard magnification <= minMagnification,
                  let panel = window as? HelpImagePreview, panel.images.count > 1 else { return nil }
            return panel
        }

        override func scrollWheel(with event: NSEvent) {
            guard let panel = pagingPanel, event.hasPreciseScrollingDeltas else {
                swipeTravel = nil
                super.scrollWheel(with: event)
                return
            }
            // 触控板双指滑动是一串滚动事件。越过阈值后锁定到下一次手势，忽略惯性尾段。
            guard event.momentumPhase.isEmpty, event.phase == .began || event.phase == .changed else {
                swipeTravel = nil
                return
            }
            if event.phase == .began { swipeTravel = .zero }
            guard var travel = swipeTravel else { return }
            travel.x += event.scrollingDeltaX
            travel.y += event.scrollingDeltaY
            guard max(abs(travel.x), abs(travel.y)) >= 40 else {
                swipeTravel = travel
                return
            }
            swipeTravel = nil
            guard abs(travel.x) > abs(travel.y) * 1.25 else { return }
            // 还原手指的物理方向，与原生 swipe 事件一致：左滑下一张，右滑上一张。
            let delta = event.isDirectionInvertedFromDevice ? -travel.x : travel.x
            panel.select(panel.index + (delta > 0 ? 1 : -1))
        }

        override func swipe(with event: NSEvent) {
            guard let panel = pagingPanel, abs(event.deltaX) > abs(event.deltaY) else {
                super.swipe(with: event)
                return
            }
            swipeTravel = nil
            panel.select(panel.index + (event.deltaX > 0 ? 1 : -1))
        }

        override init(frame: NSRect) {
            super.init(frame: frame)
            drawsBackground = false
            allowsMagnification = true
            minMagnification = 1
            maxMagnification = 8
            picture.imageScaling = .scaleProportionallyUpOrDown
            picture.animates = true
            documentView = picture
            addSubview(note, positioned: .above, relativeTo: contentView)
        }

        required init?(coder: NSCoder) { nil }

        override func layout() {
            super.layout()
            if picture.frame.size != contentSize { picture.setFrameSize(contentSize) }
            layoutNote()
        }

        override func reflectScrolledClipView(_ clipView: NSClipView) {
            super.reflectScrolledClipView(clipView)
            layoutNote()
        }

        private func layoutNote() {
            guard !note.label.stringValue.isEmpty, let image = picture.image else { return }
            // 按等比适配后的可见画面定位，排除横竖图互切产生的留白。
            let fitted = AVMakeRect(aspectRatio: image.size, insideRect: picture.bounds)
            let visible = convert(fitted, from: picture).intersection(contentView.frame)
            note.place(in: visible)
        }
    }
}
