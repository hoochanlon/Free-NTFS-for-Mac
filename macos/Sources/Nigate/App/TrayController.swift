import AppKit
import Combine
import SwiftUI



enum TrayDeviceRow {
    /// 有实测占用就跟主界面同一行文案。没有容量时只报名和状态。
    static func capacityLine(_ device: NTFSDevice) -> String? {
        guard let capacity = device.capacity else { return nil }
        return CapacityText.summary(capacity)
    }

    static func accessibilityLabel(_ device: NTFSDevice, status: String) -> String {
        if let line = capacityLine(device) {
            return "\(device.volumeName), \(status), \(line)"
        }
        return "\(device.volumeName), \(status)"
    }
}

@MainActor
final class TrayController: NSObject {
    static let shared = TrayController()
    private(set) var item: NSStatusItem?
    private weak var model: AppModel?
    /// tearDown 之后禁止再把状态栏图标装回去。扫描回调晚到一步就会让退出变成后台驻留。
    private var tornDown = false
    private var panel: NSPanel?
    private var effectView: NSVisualEffectView?
    private var hostingView: NSHostingView<TrayPopoverRoot>?
    private var resizeStrip: TrayResizeStrip?
    private var outsideMonitors: [Any] = []
    private var lastSize: CGSize = NSSize(width: TrayLayout.width, height: 200)
    private var pendingSize: CGSize?
    private let metrics = TrayMetrics()
    /// 拖底时 SwiftUI 尺寸回传可能滞后，不能把面板打回默认高。
    private var resizing = false
    /// 按下时记下：顶边、抓点相对底边、chrome = 面板高 − 列表高。拖动只改底边。
    private var resizeTop: CGFloat = 0
    private var resizeGrabOffset: CGFloat = 0
    private var resizeChrome: CGFloat = 0
    private lazy var trayLogo: NSImage? = {
        guard let url = Bundle.module.url(forResource: "AppIcon-white", withExtension: "icns", subdirectory: "AppIcons"),
              let logo = NSImage(contentsOf: url) else { return nil }
        // 原图和各状态色带复用同一张放大后的蒙版，避免叠加时二次缩放。
        return drawStatusItemCanvas { bounds in
            logo.draw(in: bounds.applying(TrayIconLayout.transform))
        }
    }()
    private var displayedSignal: TrayIconSignal?
    private var pulseShade: TrayPulseShade?
    private var progressObserver: AnyCancellable?
    private var alertObserver: AnyCancellable?
    private var pendingProgressIndicator: Task<Void, Never>?
    private var operationTimer: Timer?
    private var operationFrame = 0
    private var operationBaseImage: NSImage?
    private var operationActive = false
    private var operationDelayElapsed = false
    private var operationFailed = false

    // 只控制菜单栏绘制，保留操作状态，重新开启时可以接着显示。
    private var operationIndicatorVisible: Bool {
        guard let model, model.settings.trayOperationRing else { return false }
        return operationFailed || model.operationRing.isInteractive || operationDelayElapsed
    }

    func attach(_ model: AppModel) {
        guard !tornDown else { return }
        if self.model === model {
            reload()
            return
        }
        self.model = model
        progressObserver = model.$progressHint
            .removeDuplicates()
            .combineLatest(model.$operationRing)
            .sink { [weak self, weak model] hint, ring in
                // @Published 在赋值前通知；只绘制本轮确认框和任务交接后的最新状态。
                Task { @MainActor in
                    guard let model, self?.model === model,
                          model.progressHint == hint, model.operationRing == ring else { return }
                    self?.updateOperationProgress(hint)
                }
            }
        alertObserver = model.$alert
            .removeDuplicates()
            .sink { [weak self, weak model] alert in
                Task { @MainActor in
                    guard let self, let model, !self.tornDown, model.alert == alert else { return }
                    self.operationFailed = alert?.kind == .error
                    self.updateOperationIndicator()
                    if alert?.kind == .error, !model.isMainWindowVisible, !self.isVisible {
                        self.present()
                    }
                }
            }
        metrics.preferredListHeight = model.settings.trayListHeight.map { CGFloat($0) }
        metrics.prepareForShow(deviceCount: model.cardPresentation.cards.count)
        reload()
    }

    @objc private func accessibilityOptionsChanged(_ notification: Notification) {
        guard let model, !tornDown else { return }
        updateStatusItemTint(from: model)
        updateOperationIndicator()
    }

    func tearDown() {
        tornDown = true
        progressObserver = nil
        alertObserver = nil
        pendingProgressIndicator?.cancel()
        pendingProgressIndicator = nil
        operationTimer?.invalidate()
        operationTimer = nil
        operationBaseImage = nil
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        pulseShade?.removeFromSuperview()
        pulseShade = nil
        hidePanel()
        if let item { NSStatusBar.system.removeStatusItem(item) }
        item = nil
        hostingView = nil
        resizeStrip = nil
        effectView = nil
        panel = nil
    }

    /// 图标直接取当前卷和活动快照，避免沿用上一次挂载的活动计数。
    func reload() {
        guard !tornDown, let model else { return }
        ensureStatusItem()
        item?.button?.setAccessibilityLabel(L10n.t("tray.tooltip"))
        updateStatusItemTint(from: model)
        updateOperationIndicator()
        let appearance = NSApp.appearance
        hostingView?.appearance = appearance
        effectView?.appearance = appearance
        panel?.appearance = appearance
        updateResizeAvailability()
    }

    // 卡片数量已变，但旧列表的实测高度还在。这里只更新拖动热区，窗口大小等新布局回传。
    func updateResizeAvailability() {
        guard let model else { return }
        resizeStrip?.isEnabled = TrayListResize.canResize(deviceCount: model.cardPresentation.cards.count)
    }

    // 只混合宿主的前后两帧。SwiftUI 仍按最终内容测量高度，不插值卡片位置或面板 frame。
    private static let cardFadeKey = "tray.deviceCards"

    func fadeDeviceChange(in model: AppModel) {
        guard self.model === model, isVisible, !resizing,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
              let layer = hostingView?.layer else { return }
        let fade = CATransition()
        fade.type = .fade
        fade.duration = 0.12
        fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(fade, forKey: Self.cardFadeKey)
    }

    func prepareForAction() {}

    func syncAfterAction() {
        reload()
    }

    // 淡出开始即视为关闭。再次打开会使旧的 orderOut 回调失效。
    private var pendingPanelDismissal: UUID?
    var isVisible: Bool { !tornDown && pendingPanelDismissal == nil && panel?.isVisible == true }

    func present() {
        guard !tornDown, !isVisible else { return }
        showPanel()
    }

    func dismiss() {
        hidePanel()
    }

    @objc private func togglePanel() {
        guard !tornDown else { return }
        if isVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

    private func ensureStatusItem() {
        guard item == nil else { return }
        let created = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(accessibilityOptionsChanged(_:)),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil
        )
        created.button?.target = self
        created.button?.action = #selector(togglePanel)
        created.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        item = created
    }

    private func showPanel() {
        guard let model else { return }
        ensurePanel(model)
        guard let hostingView, let panel else { return }
        pendingPanelDismissal = nil
        lastSize = hostingView.prepareForTrayDisplay()
        resizeStrip?.isEnabled = TrayListResize.canResize(
            deviceCount: model.cardPresentation.cards.count,
            contentHeight: metrics.contentHeight
        )
        applyFrame(lastSize)
        panel.ignoresMouseEvents = false
        if !panel.isVisible { panel.alphaValue = 0 }
        panel.makeKeyAndOrderFront(nil)
        fadePanel(panel, showing: true)
        startOutsideClickMonitor()
    }

    private func hidePanel() {
        hostingView?.layer?.removeAnimation(forKey: Self.cardFadeKey)
        pendingSize = nil
        if resizing {
            NSCursor.pop()
        }
        resizing = false
        stopOutsideClickMonitor()
        guard let panel, panel.isVisible else { return }
        if tornDown {
            pendingPanelDismissal = nil
            panel.orderOut(nil)
        } else if pendingPanelDismissal == nil {
            panel.ignoresMouseEvents = true
            fadePanel(panel, showing: false)
        }
    }

    private func fadePanel(_ panel: NSPanel, showing: Bool) {
        let alpha: CGFloat = showing ? 1 : 0
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            panel.alphaValue = alpha
            if !showing { panel.orderOut(nil) }
            return
        }
        let dismissal = showing ? nil : UUID()
        pendingPanelDismissal = dismissal
        NSAnimationContext.runAnimationGroup { context in
            context.duration = PopupMotion.duration
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().alphaValue = alpha
        } completionHandler: { [weak self] in
            guard let dismissal else { return }
            Task { @MainActor in
                guard let self, self.pendingPanelDismissal == dismissal else { return }
                self.panel?.orderOut(nil)
                self.pendingPanelDismissal = nil
            }
        }
    }

    private func ensurePanel(_ model: AppModel) {
        if panel != nil, hostingView != nil { return }
        let root = TrayPopoverRoot(model: model, metrics: metrics) { [weak self] size in
            self?.scheduleSizeUpdate(size)
        }
        let hosted = TrayHostingView(rootView: root)
        hosted.sizingOptions = .intrinsicContentSize
        hosted.safeAreaRegions = []
        hosted.appearance = NSApp.appearance

        let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: lastSize))
        effect.material = .menu
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.autoresizingMask = [.width, .height]
        hosted.frame = effect.bounds
        hosted.autoresizingMask = [.width, .height]
        effect.addSubview(hosted)

        let strip = TrayResizeStrip(frame: NSRect(x: 0, y: 0, width: lastSize.width, height: TrayLayout.resizeStripHeight))
        strip.autoresizingMask = [.width]
        strip.onBegin = { [weak self] in self?.beginResize() }
        strip.onTrack = { [weak self] in self?.trackResize() }
        strip.onEnd = { [weak self] in self?.endResize() }
        effect.addSubview(strip)

        let panel = TrayPanel(
            contentRect: NSRect(origin: .zero, size: lastSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.animationBehavior = .none
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.appearance = NSApp.appearance
        panel.contentView = effect
        self.effectView = effect
        self.hostingView = hosted
        self.resizeStrip = strip
        self.panel = panel
        applyPanelShape()
    }

    // 同一轮布局可能连续回传多个高度。只在布局结束后提交最后一个，包括回到原高度的情况。
    private func scheduleSizeUpdate(_ size: CGSize) {
        guard !resizing else { return }
        let scheduled = pendingSize != nil
        pendingSize = size
        guard !scheduled else { return }
        Task { @MainActor [weak self] in
            guard let self, let latest = self.pendingSize else { return }
            self.pendingSize = nil
            guard self.panel?.isVisible == true, !self.resizing else { return }
            self.handleSize(latest)
        }
    }

    private func handleSize(_ size: CGSize) {
        let next = NSSize(width: max(size.width, 1), height: max(size.height, 1))
        guard abs(next.width - lastSize.width) > 0.5 || abs(next.height - lastSize.height) > 0.5 else { return }
        lastSize = next
        applyFrame(next)
    }

    private func applyFrame(_ size: CGSize) {
        guard let panel else { return }
        let fitted = NSSize(width: max(size.width, 1), height: max(size.height, 1))
        let origin = panelOrigin(for: fitted)
        // 窗口、背景和内容先一起对齐，避免立即绘制新窗口里的旧画面。
        panel.setFrame(NSRect(origin: origin, size: fitted), display: false, animate: false)
        let bounds = NSRect(origin: .zero, size: fitted)
        effectView?.frame = bounds
        hostingView?.frame = bounds
        resizeStrip?.frame = NSRect(
            x: 0,
            y: 0,
            width: bounds.width,
            height: TrayLayout.resizeStripHeight
        )
        if let strip = resizeStrip {
            panel.invalidateCursorRects(for: strip)
        }
        applyPanelShape()
    }

    /// 拖动中只改 frame：顶边钉住，底边跟鼠标。圆角和阴影放到松开后再铺。
    private func applyLiveFrame(_ size: CGSize) {
        guard let panel else { return }
        let fitted = NSSize(width: max(size.width, 1), height: max(size.height, 1))
        let origin = panelOrigin(for: fitted)
        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = 0
        panel.setFrame(NSRect(origin: origin, size: fitted), display: true)
        NSAnimationContext.endGrouping()
    }

    private func beginResize() {
        pendingSize = nil
        resizing = true
        NSCursor.resizeUpDown.push()
        resizeChrome = max(lastSize.height - metrics.listHeight, 0)
        resizeGrabOffset = NSEvent.mouseLocation.y - (panel?.frame.minY ?? 0)
        resizeTop = panel?.frame.maxY ?? 0
    }

    /// 用鼠标绝对位置算高度，不要累加 deltaY。抓点一直贴在底边上。
    private func trackResize() {
        guard let model else { return }
        let desiredBottom = NSEvent.mouseLocation.y - resizeGrabOffset
        let desiredPanel = resizeTop - desiredBottom
        let nextList = TrayListResize.clamp(
            desiredPanel - resizeChrome,
            deviceCount: model.cardPresentation.cards.count,
            contentHeight: metrics.contentHeight
        )
        let nextPanel = resizeChrome + nextList
        guard abs(nextPanel - lastSize.height) > 0.05 else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            metrics.listHeight = nextList
        }
        lastSize = CGSize(width: TrayLayout.width, height: nextPanel)
        applyLiveFrame(lastSize)
    }

    private func endResize() {
        guard resizing else { return }
        resizing = false
        NSCursor.pop()
        applyFrame(lastSize)
        rememberListHeight()
    }

    private func rememberListHeight() {
        guard let model else { return }
        metrics.preferredListHeight = metrics.listHeight
        let value = Double(metrics.listHeight)
        guard model.settings.trayListHeight != value else { return }
        model.settings.trayListHeight = value
        model.persist()
    }

    /// behindWindow 材质不走 CALayer 圆角，窗口仍是矩形，底角会漏出直角。
    /// maskImage 裁的是窗口 alpha；阴影才能跟着圆角走。
    private func applyPanelShape() {
        let radius = TrayLayout.cornerRadius
        if let effect = effectView {
            if effect.maskImage == nil {
                effect.maskImage = Self.stretchableRoundedMask(radius: radius)
            }
            clipRounded(effect, radius: radius)
        }
        if let hosted = hostingView {
            clipRounded(hosted, radius: radius)
        }
        panel?.invalidateShadow()
    }

    private func clipRounded(_ view: NSView, radius: CGFloat) {
        view.wantsLayer = true
        view.clipsToBounds = true
        view.layer?.cornerRadius = radius
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
    }

    private static func stretchableRoundedMask(radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    private func panelOrigin(for size: CGSize) -> CGPoint {
        guard let button = item?.button, let window = button.window else {
            return .zero
        }
        var buttonScreen = window.convertToScreen(button.convert(button.bounds, to: nil))
        // 状态栏窗口下沿才是菜单栏底。按钮自己的 22pt 框会缩在栏内，用更低的那条边贴。
        buttonScreen.origin.y = min(buttonScreen.minY, window.frame.minY)
        let visible = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
        return TrayPanelPlacement.origin(button: buttonScreen, size: size, visible: visible)
    }

    private func startOutsideClickMonitor() {
        stopOutsideClickMonitor()
        let mouse: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mouse, handler: { [weak self] _ in
            let point = NSEvent.mouseLocation
            Task { @MainActor in self?.dismissIfClickOutside(at: point) }
        }) {
            outsideMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mouse, handler: { [weak self] event in
            let point = event.window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation
            Task { @MainActor in self?.dismissIfClickOutside(at: point) }
            return event
        }) {
            outsideMonitors.append(local)
        }
        if let escape = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            if event.keyCode == 53 {
                if let model = self?.model, !model.isMainWindowVisible, model.alert != nil {
                    model.alert = nil
                } else {
                    Task { @MainActor in self?.hidePanel() }
                }
                return nil
            }
            return event
        }) {
            outsideMonitors.append(escape)
        }
    }

    private func stopOutsideClickMonitor() {
        for monitor in outsideMonitors {
            NSEvent.removeMonitor(monitor)
        }
        outsideMonitors.removeAll()
    }

    private func dismissIfClickOutside(at point: NSPoint) {
        guard let panel, panel.isVisible else { return }
        let statusItemFrame: NSRect?
        if let button = item?.button, let window = button.window {
            statusItemFrame = window.convertToScreen(button.convert(button.bounds, to: nil))
        } else {
            statusItemFrame = nil
        }
        guard TrayPanelDismissal.shouldDismiss(
            at: point,
            panelFrame: panel.frame,
            statusItemFrame: statusItemFrame
        ) else { return }
        hidePanel()
    }

    private func updateOperationProgress(_ hint: String?) {
        guard !tornDown else { return }
        let active = hint != nil
        guard active != operationActive else {
            updateOperationIndicator()
            return
        }
        operationActive = active
        pendingProgressIndicator?.cancel()
        pendingProgressIndicator = nil
        operationDelayElapsed = false
        updateOperationIndicator()
        if active {
            pendingProgressIndicator = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled, let self, self.operationActive, !self.tornDown else { return }
                self.operationDelayElapsed = true
                self.updateOperationIndicator()
            }
        }
    }

    private func updateOperationIndicator() {
        guard !tornDown, let button = item?.button else { return }
        let description = operationFailed
            ? (model?.alert?.message ?? L10n.t("tray.tooltip"))
            : (model?.progressHint ?? L10n.t("tray.tooltip"))
        button.setAccessibilityLabel(description)
        let visible = operationIndicatorVisible
        let animate = visible && !operationFailed && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        pulseShade?.isHidden = visible
        if animate && operationTimer == nil {
            let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self, !self.tornDown else { return }
                    self.operationFrame = (self.operationFrame + 1) % 16
                    self.renderOperationIcon()
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            operationTimer = timer
        } else if !animate {
            operationTimer?.invalidate()
            operationTimer = nil
            operationFrame = 0
        }
        renderOperationIcon()
    }

    private func renderOperationIcon() {
        guard let button = item?.button, let base = operationBaseImage else { return }
        guard operationIndicatorVisible else {
            button.image = base
            return
        }
        button.image = TrayOperationArtwork.image(
            over: base, angle: CGFloat(operationFrame) * 22.5,
            actions: model?.operationRing.actions ?? [], failed: operationFailed
        )
    }

    private func updateStatusItemTint(from model: AppModel) {
        guard let button = item?.button else { return }
        let signal = TrayIconSignal(
            devices: model.devices, activity: model.activitySnapshot,
            enabled: model.settings.trayActivityPulse,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        )
        guard signal != displayedSignal else { return }
        displayedSignal = signal
        pulseShade?.removeFromSuperview()
        pulseShade = nil

        guard let trayLogo else {
            operationBaseImage = NSImage(systemSymbolName: "externaldrive.fill", accessibilityDescription: "Nigate")
            renderOperationIcon()
            return
        }
        let icon = signal.bands.isEmpty ? trayLogo : tintedLogo(trayLogo, signal: signal, shade: false)
        operationBaseImage = drawStatusItemCanvas { bounds in
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.7)
            shadow.shadowBlurRadius = 1.2
            shadow.set()
            icon.draw(in: bounds)
        }
        renderOperationIcon()

        guard !signal.pulsing.isEmpty else { return }
        let shade = TrayPulseShade(frame: button.bounds)
        shade.imageScaling = button.imageScaling
        shade.autoresizingMask = [.width, .height]
        shade.image = tintedLogo(trayLogo, signal: signal, shade: true)
        shade.setAccessibilityElement(false)
        shade.isHidden = operationIndicatorVisible
        button.addSubview(shade)
        shade.start(fromWhite: signal.pulsesFromWhite)
        pulseShade = shade
    }

    private func tintedLogo(_ logo: NSImage, signal: TrayIconSignal, shade: Bool) -> NSImage {
        drawStatusItemCanvas { bounds in
            // 先画相邻的色带，再用原图的透明度裁切；阴影不参与分色。
            let width = bounds.width / CGFloat(signal.bands.count)
            for (index, band) in signal.bands.enumerated() {
                guard let color = signal.color(for: band, shade: shade) else { continue }
                let start = (CGFloat(index) * width).rounded()
                let end = (CGFloat(index + 1) * width).rounded()
                color.setFill()
                NSRect(x: start, y: 0, width: end - start, height: bounds.height).fill()
            }
            logo.draw(in: bounds, from: .zero, operation: .destinationIn, fraction: 1)
        }
    }

    private func drawStatusItemCanvas(_ draw: (NSRect) -> Void) -> NSImage {
        let size = TrayIconLayout.size
        let image = NSImage(size: size)
        image.lockFocus()
        NSGraphicsContext.current?.shouldAntialias = true
        NSGraphicsContext.current?.imageInterpolation = .high
        draw(NSRect(origin: .zero, size: size))
        image.unlockFocus()
        image.isTemplate = false
        image.accessibilityDescription = "Nigate"
        return image
    }
}

/// 不激活应用也能成为 key，托盘按钮才能点。Dock 保持 accessory。
private final class TrayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// 底部拖高。mouseDragged 会跟着手势离开视图，SwiftUI 手势做不到。
/// 拖动过程只上报，高度用鼠标屏幕坐标算，不走 deltaY。
private final class TrayResizeStrip: NSView {
    var isEnabled: Bool = false {
        didSet {
            guard isEnabled != oldValue else { return }
            window?.invalidateCursorRects(for: self)
        }
    }
    var onBegin: (() -> Void)?
    var onTrack: (() -> Void)?
    var onEnd: (() -> Void)?

    override var isOpaque: Bool { false }
    override var mouseDownCanMoveWindow: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard isEnabled else { return nil }
        return super.hitTest(point)
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        onBegin?()
    }

    override func mouseDragged(with event: NSEvent) {
        guard isEnabled else { return }
        onTrack?()
    }

    override func mouseUp(with event: NSEvent) {
        onEnd?()
    }

    override func resetCursorRects() {
        if isEnabled {
            addCursorRect(bounds, cursor: .resizeUpDown)
        }
    }
}

/// 透明宿主。默认 NSHostingView 会垫一层窗口底，把菜单栏毛玻璃盖住。
private final class TrayHostingView: NSHostingView<TrayPopoverRoot> {
    override var isOpaque: Bool { false }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        clearBackground()
    }

    override func layout() {
        super.layout()
        clearBackground()
    }

    private func clearBackground() {
        wantsLayer = true
        layer?.isOpaque = false
        layer?.backgroundColor = NSColor.clear.cgColor
    }
}
