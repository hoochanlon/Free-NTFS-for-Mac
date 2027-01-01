import SwiftUI
import AppKit

enum Palette {
    static let accent = Color(red: 0, green: 0.48, blue: 1)
    /// 关于图标：浅一点的信息蓝，不要海军深蓝。
    static let about = Color(red: 0.29, green: 0.64, blue: 1)
    static let success = Color(red: 0.20, green: 0.78, blue: 0.35)
    static let warning = Color(red: 1, green: 0.58, blue: 0)
    static let error = Color(red: 1, green: 0.23, blue: 0.19)
    static let coffee = Color(red: 0.55, green: 0.27, blue: 0.07)
    static let smart = Color(red: 0.10, green: 0.61, blue: 0.56)
    static let heart = Color(red: 0.92, green: 0.28, blue: 0.40)
    /// GitHub 常用紫（图标与项目地址同色）。
    static let github = Color(red: 0.51, green: 0.31, blue: 0.87)
    /// 博客 / RSS 常用橙。
    static let blog = Color(red: 0.95, green: 0.40, blue: 0.13)
    /// 邮箱常用红，避免三条联系方式都落成链接蓝。
    static let mail = Color(red: 0.91, green: 0.26, blue: 0.21)
}

private struct LinkPointerModifier: ViewModifier {
    @Environment(\.isDialogBackgroundLocked) private var locked

    func body(content: Content) -> some View {
        content
            .overlay {
                if !locked {
                    LinkCursorProbe()
                        .allowsHitTesting(false)
                }
            }
            .onHover { hovering in
                guard !locked else { return }
                // SwiftUI 会在同一轮把光标改回箭头/I 形，推迟一拍才能稳住手形。
                DispatchQueue.main.async {
                    if hovering {
                        NSCursor.pointingHand.set()
                    } else {
                        NSCursor.arrow.set()
                    }
                }
            }
    }
}

private struct LinkCursorProbe: NSViewRepresentable {
    func makeNSView(context: Context) -> LinkCursorView {
        LinkCursorView()
    }

    func updateNSView(_ nsView: LinkCursorView, context: Context) {}
}

/// 点击穿透，只用跟踪区域把手形钉在链接上。
private final class LinkCursorView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(
            NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect, .cursorUpdate],
                owner: self,
                userInfo: nil
            )
        )
    }

    override func cursorUpdate(with event: NSEvent) {
        NSCursor.pointingHand.set()
    }

    override func mouseEntered(with event: NSEvent) {
        NSCursor.pointingHand.set()
    }

    override func mouseExited(with event: NSEvent) {
        NSCursor.arrow.set()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

extension EnvironmentValues {
    @Entry var isDialogBackgroundLocked = false
}

extension View {
    func linkPointer() -> some View {
        modifier(LinkPointerModifier())
    }

    /// 弹窗下方禁用滚动和点击；AppKit 的光标区域不受 SwiftUI 命中测试控制。
    func dialogBackgroundLocked(_ locked: Bool) -> some View {
        scrollDisabled(locked)
            .allowsHitTesting(!locked)
            .transformEnvironment(\.isDialogBackgroundLocked) { $0 = $0 || locked }
    }
}

/// 系统 sheet 和 alert 由 macOS 负责过渡；自绘弹层和菜单栏面板共用淡入淡出的时长和曲线。
enum PopupMotion {
    static let duration: TimeInterval = 0.18
    static let animation = Animation.easeInOut(duration: duration)
}

/// 灵动岛只保留最新进度，独立的操作结果则按到达顺序显示。
struct IslandNoticeQueue {
    struct Input: Equatable {
        let enabled: Bool
        let progress: String?
        let toast: AppToast?
        var batchProgress: String? = nil
        var progressKey: DeviceNotice.Key? = nil
        var detail: DeviceNotice.Detail? = nil
    }

    struct Message: Hashable {
        let text: String
        let isProgress: Bool
        var isBatch = false
        var deviceKey: DeviceNotice.Key? = nil
        var isError = false
        var isUpdateCheck = false
        var detail: DeviceNotice.Detail? = nil

        var isFormatWarning: Bool { isProgress && deviceKey?.action == .format }

        var iconTint: Color { isError ? .red : .mint }

        static func toast(_ toast: AppToast) -> Self {
            Self(text: toast.text, isProgress: false, isError: toast.isError)
        }

        static func deviceResult(_ result: DeviceNotice.Result) -> Self {
            Self(text: result.text, isProgress: result.key.phase == .progress, isBatch: result.isBatch,
                 deviceKey: result.key, isError: result.isError, detail: result.detail)
        }

        var minimumDuration: Duration {
            // 按实际字宽估算阅读量，中英文混排、分行的卷名都计入。进度只限制最短停留时间。
            let width = text.split(whereSeparator: \.isNewline).reduce(CGFloat.zero) {
                $0 + RootView.NoticeLayout.width(String($1))
            }
            let seconds = 1.2 + Double(width) / 120
            return .seconds(min(isProgress ? 4 : 6, max(2, seconds)))
        }
    }

    private(set) var current: Message?
    private(set) var deadline: ContinuousClock.Instant?
    private var progress: Message?
    private var pendingToasts: [Message] = []
    private var successBurst: (start: ContinuousClock.Instant, keys: [DeviceNotice.Key], message: Message)?

    mutating func update(_ input: Input, at now: ContinuousClock.Instant = .now) {
        guard input.enabled else {
            self = IslandNoticeQueue()
            return
        }
        if let toast = input.toast {
            enqueue(.toast(toast))
        }
        // 批量操作跨卷共用一个进度，忽略单卷进度的更新和短暂清空。
        let next = (input.batchProgress ?? input.progress).map {
            Message(text: $0, isProgress: true, isBatch: input.batchProgress != nil,
                    deviceKey: input.progressKey, detail: input.detail)
        }
        // 目标计数和任务构成原位刷新，不重新计时；无关的短暂进度仍只显示最后一条。
        if let next, let shown = current, shown.isProgress, next.deviceKey != nil,
           shown.isFormatWarning == next.isFormatWarning,
           next.isBatch || shown.isBatch || next.deviceKey == shown.deviceKey {
            current = next
        }
        // 长操作结束后也留一点空隙等结果，避免胶囊刚收起又弹出。
        if progress != nil, next == nil, current?.isProgress == true, pendingToasts.isEmpty {
            deadline = max(deadline ?? now, now + .milliseconds(300))
        }
        progress = next
        advance(at: now)
    }

    // 仅合并已通过身份去重的连续单卷成功事件，错误、取消、重命名等独立保留。
    mutating func enqueueDeviceResult(_ result: DeviceNotice.Result, at now: ContinuousClock.Instant = .now) {
        let message = Message.deviceResult(result)
        if case .success(renamedTo: nil) = result.key.phase, !result.isBatch,
           result.key.action != .format, result.key.action != .rename {
            if let burst = successBurst, now - burst.start <= .milliseconds(800),
               (pendingToasts.last ?? current) == burst.message {
                let keys = burst.keys + [result.key]
                let merged = Message.deviceResult(DeviceNotice.taskSummary(keys, completed: true))
                successBurst = (burst.start, keys, merged)
                if pendingToasts.isEmpty {
                    current = merged
                    deadline = now + merged.minimumDuration
                } else {
                    pendingToasts[pendingToasts.count - 1] = merged
                }
                return
            }
            successBurst = (now, [result.key], message)
        } else {
            successBurst = nil
        }
        pendingToasts.append(message)
        advance(at: now)
    }

    // 手动检查的开始和结果即使与正在显示的文案相同，也要按顺序显示。
    mutating func enqueueUpdateCheck(_ toast: AppToast, at now: ContinuousClock.Instant = .now) {
        var message = Message.toast(toast)
        message.isUpdateCheck = true
        pendingToasts.append(message)
        advance(at: now)
    }

    private mutating func enqueue(_ message: Message) {
        guard pendingToasts.last != message, current != message else { return }
        pendingToasts.append(message)
    }

    mutating func advance(at now: ContinuousClock.Instant = .now) {
        // 格式化警告始终在最前；被打断的结果稍后重新给足阅读时间。
        if let progress, progress.isFormatWarning, current != progress {
            if let current, !current.isProgress { pendingToasts.insert(current, at: 0) }
            current = progress
            deadline = now + progress.minimumDuration
            return
        }
        let errorIndex = pendingToasts.firstIndex(where: \.isError)
        let interrupt = current?.isProgress == true && errorIndex != nil && progress?.isFormatWarning != true
        if let deadline, now < deadline, !interrupt { return }
        deadline = nil
        if let errorIndex, progress?.isFormatWarning != true {
            // 检查更新的开始提示也可能还在排队，不能先显示失败、再显示正在检查。
            let index = pendingToasts[errorIndex].isUpdateCheck
                ? pendingToasts[...errorIndex].firstIndex(where: \.isUpdateCheck) ?? errorIndex
                : errorIndex
            current = pendingToasts.remove(at: index)
        } else if let progress {
            guard progress != current else { return }
            current = progress
        } else if !pendingToasts.isEmpty {
            current = pendingToasts.removeFirst()
        } else {
            current = nil
        }
        if let current { deadline = now + current.minimumDuration }
    }
}

/// 队列清空时先保留最后一条消息的尺寸，等胶囊收完才移除视图。
private struct IslandNoticePresentation: View {
    let message: IslandNoticeQueue.Message?
    let reduceMotion: Bool
    @State private var retained: IslandNoticeQueue.Message?
    @State private var expanded: Bool
    @State private var availableWidth = RootView.NoticeLayout.maxWidth

    init(message: IslandNoticeQueue.Message?, reduceMotion: Bool) {
        self.message = message
        self.reduceMotion = reduceMotion
        _expanded = State(initialValue: message != nil)
    }

    var body: some View {
        ZStack(alignment: .top) {
            if let visible = message ?? retained {
                RootView.noticeFrame(visible, expansion: expanded ? 1 : 0, reduceMotion: reduceMotion,
                                     availableWidth: availableWidth)
                    .transition(.identity)
            }
        }
        .frame(maxWidth: RootView.NoticeLayout.maxWidth)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
        .onChange(of: message, initial: true) { _, next in
            if let next { retained = next }
            let show = next != nil
            guard show != expanded else { return }
            // 每个方向只走一条曲线，展开早些提速，收起稍快，不在中途刹停或折返。
            let motion = show
                ? Animation.timingCurve(0.20, 0, 0.22, 1, duration: 0.36)
                : Animation.timingCurve(0.36, 0, 0.50, 1, duration: 0.30)
            withAnimation(reduceMotion ? nil : motion, completionCriteria: .removed) {
                expanded = show
            } completion: {
                // 收拢途中来了新消息时，沿用同一个胶囊反向展开。
                if !show && !expanded { retained = nil }
            }
        }
    }
}

/// 在固定的布局区域内只改变绘制路径，避免每帧测量和调整背景的 frame。
private struct IslandCapsule: InsettableShape {
    var expansion: CGFloat
    var insetAmount: CGFloat = 0

    var animatableData: CGFloat {
        get { expansion }
        set { expansion = newValue }
    }

    func inset(by amount: CGFloat) -> Self {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        // 高度先于宽度展开，收起时保留饱满的圆头，文字始终在胶囊内。
        let remaining = 1 - min(1, max(0, expansion))
        let dx = rect.width * remaining / 2 + insetAmount
        let dy = rect.height * remaining * remaining / 2 + insetAmount
        guard dx < rect.width / 2, dy < rect.height / 2 else { return Path() }
        return Capsule().path(in: rect.insetBy(dx: dx, dy: dy))
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var notices = IslandNoticeQueue()
    @State private var dependencyCheckInProgress = false

    private var popupAnimation: Animation? {
        reduceMotion ? nil : PopupMotion.animation
    }

    private var skinPageAnimation: Animation? {
        guard !reduceMotion else { return nil }
        return model.tab == .skins ? .easeOut(duration: 0.20) : .easeInOut(duration: 0.14)
    }

    var body: some View {
        VStack(spacing: 0) {
            TitleChrome()
                .zIndex(1)
            tabBar
            Divider()
            ZStack {
                switch model.tab {
                case .dependencies: DependenciesPane(isChecking: $dependencyCheckInProgress)
                case .devices: DevicesPane()
                case .help: HelpPane()
                case .settings: SettingsPane()
                case .skins:
                    SkinsPane()
                        .transition(.opacity.combined(with: .offset(y: 6)))
                        .zIndex(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // 只在进出皮肤页时过渡，普通标签之间仍直接切换。
            .animation(skinPageAnimation, value: model.tab == .skins)
            .dialogBackgroundLocked(model.hasPresentedDialog)
        }
        .id(model.languageStamp)
        .frame(minWidth: WindowLayout.width, maxWidth: WindowLayout.width, minHeight: WindowLayout.minHeight)
        .background {
            // 背景铺到窗口顶边，标题栏控件仍按安全区布局。
            SkinBackground().ignoresSafeArea(.container, edges: .top)
        }
        .background(MainWindowLock())
        .updatePanelOverlay(model.updates)
        .disabled(model.alert != nil)
        .accessibilityHidden(model.alert != nil)
        .sheet(item: Binding(
            get: { model.passwordSheet },
            set: { [id = model.passwordSheet?.id] sheet in
                // 旧弹窗退场时，下一次授权可能已经开始。
                if sheet == nil, let id { model.cancelPassword(for: id) }
            }
        )) { sheet in
            PasswordSheet(state: sheet)
                .interactiveDismissDisabled(model.passwordValidationInProgress)
                .background { SkinBackground(surface: .dialog).ignoresSafeArea() }
        }
        .sheet(isPresented: $model.aboutOpen) {
            AboutSheet()
                .background { SkinBackground(surface: .dialog).ignoresSafeArea() }
        }
        .sheet(isPresented: $model.supportOpen) {
            SupportSheet()
                .background { SkinBackground(surface: .dialog).ignoresSafeArea() }
        }
        .sheet(item: $model.renameDevice) { device in
            RenameSheet(device: device)
                .background { SkinBackground(surface: .dialog).ignoresSafeArea() }
        }
        .overlay {
            GeometryReader { proxy in
                windowModal(size: proxy.size)
            }
        }
        .overlay {
            // 提示独立延伸到红绿灯所在的标题栏，不改变主内容的安全区。
            topNotice
                .padding(.top, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea(.container, edges: .top)
                .allowsHitTesting(false)
        }
        .onReceive(model.updateCheckNotices) { toast in
            guard model.settings.dynamicIslandHints else { return }
            notices.enqueueUpdateCheck(toast)
        }
        .onReceive(model.deviceResults) { result in
            notices.enqueueDeviceResult(result)
        }
        .onChange(of: noticeInput, initial: true) { _, input in
            notices.update(input)
            // 临时消息交给显示队列计时；关闭时直接丢弃，重新开启只恢复进行中的操作。
            if let toast = input.toast, model.toast == toast { model.toast = nil }
        }
        .task(id: notices.deadline) {
            guard let deadline = notices.deadline else { return }
            do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
            guard notices.deadline == deadline else { return }
            notices.advance()
        }
        // 放在所有 sheet 和确认层的外侧，让弹窗首帧就能读取主窗口已解码的图片。
        .modifier(SkinImageProvider())
        .preferredColorScheme(model.settings.themeIsLight ? .light : .dark)
    }

    enum NoticeLayout {
        static var font: NSFont { .systemFont(ofSize: 12, weight: .semibold) }
        static let maxWidth: CGFloat = 640
        static let minHeight: CGFloat = 34
        static let inset: CGFloat = 16
        static let iconSpace: CGFloat = 22
        static let maxTextWidth = maxWidth - 2 * inset - iconSpace
        static let formatTrailingPadding: CGFloat = 4
        static let minimumScale: CGFloat = 0.9

        static func width(_ line: String) -> CGFloat {
            (line as NSString).size(withAttributes: [.font: font]).width
        }

        static func displayText(_ message: IslandNoticeQueue.Message, available: CGFloat) -> String {
            guard let detail = message.detail, let split = message.text.firstIndex(of: "\n"),
                  let first = detail.items.first else { return displayText(message.text) }
            let heading = String(message.text[...split])
            let limit = min(available, maxTextWidth)
            if width(detail.line(detail.items)) <= limit { return message.text }

            // 先保留完整卷名和剩余数量，单个卷名过长时从中间缩短，保留分区编号。
            func line(_ visible: [String]) -> String {
                let remaining = detail.items.count - visible.count
                guard remaining > 0 else { return detail.line(visible) }
                return detail.line(visible) + " · " + L10n.t("island.more", ["count": String(remaining)])
            }
            var visible: [String] = []
            for item in detail.items {
                guard width(line(visible + [item])) <= limit else { break }
                visible.append(item)
            }
            if !visible.isEmpty { return heading + line(visible) }
            var low = 0, high = first.count
            func shortened(_ count: Int) -> String {
                line([String(first.prefix((count + 1) / 2)) + "…" + first.suffix(count / 2)])
            }
            while low < high {
                let mid = (low + high + 1) / 2
                if width(shortened(mid)) <= limit { low = mid } else { high = mid - 1 }
            }
            return heading + shortened(low)
        }

        static func displayText(_ text: String) -> String {
            guard !text.contains(where: \.isNewline),
                  let colon = text.firstIndex(of: "：") ?? text.range(of: ": ")?.lowerBound,
                  colon != text.startIndex else { return text }

            // 短提示保持单行；长提示按实际字宽判断，避免把最后一个卷名单独挤到下一行。
            guard width(text) > 320 else { return text }
            let title = String(text[...colon])
            let detail = text[text.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            // 任一段放不下一行时保留自然折行，让长提示能利用两行的全部空间。
            guard !detail.isEmpty, width(title) <= maxTextWidth, width(detail) <= maxTextWidth else { return text }
            return title + "\n" + detail
        }
    }

    private var noticeInput: IslandNoticeQueue.Input {
        let progress = model.islandProgress
        return .init(
            enabled: model.settings.dynamicIslandHints,
            progress: progress?.text ?? (dependencyCheckInProgress ? L10n.t("dependencies.checking") : nil),
            toast: model.toast,
            batchProgress: progress?.isBatch == true ? progress?.text : nil,
            progressKey: progress?.key,
            detail: progress?.detail
        )
    }

    private var topNotice: some View {
        var message = notices.current
        // 应用内检查直接跟随请求，不排队，避免面板展开后仍显示“正在检查”。
        if NigateBuildConfig.downloadsUpdates, message == nil || message?.isUpdateCheck == true {
            if model.updates.isPanelPresented {
                message = nil
            } else if model.isCheckingUpdates {
                message = .init(text: L10n.t("about.checkingUpdates"), isProgress: false, isUpdateCheck: true)
            }
        }
        return Self.noticeView(model.settings.dynamicIslandHints ? message : nil, reduceMotion: reduceMotion)
    }

    static func noticeView(_ message: IslandNoticeQueue.Message?, reduceMotion: Bool) -> some View {
        IslandNoticePresentation(message: message, reduceMotion: reduceMotion)
    }

    @ViewBuilder
    private static func noticeLabel(_ message: IslandNoticeQueue.Message, available: CGFloat) -> some View {
        let text = NoticeLayout.displayText(message, available: available)
        if message.isFormatWarning, let split = text.lastIndex(of: "\n") {
            // 长卷名可以省略，但不能挤掉第二行的安全提醒。
            VStack(spacing: 1) {
                Text(verbatim: String(text[..<split])).truncationMode(.middle)
                Text(verbatim: String(text[text.index(after: split)...]))
            }
            .lineLimit(1)
            // 两行文字靠近胶囊的圆弧，末尾略多留一点空间。
            .padding(.trailing, NoticeLayout.formatTrailingPadding)
            .accessibilityElement(children: .ignore)
        } else if message.detail != nil, let split = text.firstIndex(of: "\n") {
            // 两行独立排版，避免较长的标题把失败卷名挤出胶囊。
            VStack(spacing: 1) {
                Text(verbatim: String(text[..<split])).truncationMode(.middle)
                Text(verbatim: String(text[text.index(after: split)...]))
            }
            .lineLimit(1)
            .accessibilityElement(children: .ignore)
        } else {
            Text(verbatim: text).lineLimit(2)
        }
    }

    static func noticeFrame(_ message: IslandNoticeQueue.Message, expansion: CGFloat, reduceMotion: Bool,
                            availableWidth: CGFloat = NoticeLayout.maxWidth) -> some View {
        noticeLabel(message, available: availableWidth - 2 * NoticeLayout.inset - NoticeLayout.iconSpace)
            .font(Font(NoticeLayout.font))
            .multilineTextAlignment(.center)
            .minimumScaleFactor(NoticeLayout.minimumScale)
            .accessibilityLabel(Text(verbatim: message.text))
            .id(message)
            .transition(.opacity)
            // 只在图标侧预留空间，让图标和文字作为整体居中。
            .padding(.leading, NoticeLayout.iconSpace)
            .overlay(alignment: .leading) {
                if message.isProgress {
                    ProgressView()
                        .controlSize(.small)
                        .tint(message.iconTint)
                        .environment(\.colorScheme, .dark)
                } else {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(message.iconTint)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, NoticeLayout.inset)
            .frame(minHeight: NoticeLayout.minHeight)
            // 内容切换和外壳收放分别计时，连续消息不重播收放动画。
            .animation(reduceMotion ? nil : PopupMotion.animation, value: message)
            // 内容只做等比缩放，和外壳共用同一条动画曲线，不重新排版文字。
            .scaleEffect(expansion)
            .opacity(Double(expansion))
            .background {
                let capsule = IslandCapsule(expansion: expansion)
                capsule.fill(.black)
                    .overlay { capsule.strokeBorder(.white.opacity(0.16), lineWidth: 0.75) }
                    .shadow(color: .black.opacity(0.2), radius: 5, y: 2)
            }
    }

    private func windowModal(size: CGSize) -> some View {
        let alert = model.alert
        let isPresented = alert != nil || model.quitConfirmOpen || model.windowConfirm != nil
        return ZStack {
            // 切换确认卡片时复用整窗遮罩，保留灰底拖动窗口的热区。
            if isPresented {
                Color.black.opacity(0.46)
                    .overlay { WindowMoveScrim().frame(width: size.width, height: size.height) }
                    .transition(.opacity)
            }
            if let alert {
                AppAlertCard(alert: alert).inWindow
                    .transition(.opacity)
                    .zIndex(1)
            } else if model.quitConfirmOpen {
                QuitConfirmSheet()
                    .transition(.opacity)
                    .zIndex(1)
            } else if let confirm = model.windowConfirm {
                WindowConfirmCard(confirm: confirm)
                    .id(confirm.id)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(popupAnimation, value: alert?.id)
        .animation(popupAnimation, value: model.quitConfirmOpen)
        .animation(popupAnimation, value: model.windowConfirm?.id)
        // 关闭即放行点击，不让淡出中的拖窗遮罩截走下一次操作。
        .allowsHitTesting(isPresented)
    }

    private var tabBar: some View {
        MainTabBar()
    }
}

struct MainTabBar: View {
    // 与托盘的两行状态区留出相近的宽度，计数变化时不挪动标签。
    static let minimumStatusWidth: CGFloat = 300
    static let inset: CGFloat = 16
    static let gap: CGFloat = 12

    var body: some View {
        HStack(spacing: Self.gap) {
            MainTabButtons().layoutPriority(1)
            ChromeStatus(compact: false)
                .frame(minWidth: Self.minimumStatusWidth, maxWidth: .infinity,
                       minHeight: 32, alignment: .trailing)
        }
        .padding(.horizontal, Self.inset)
        .padding(.vertical, 8)
    }
}

struct MainTabButtons: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            MainTabRow(horizontalPadding: 12)
            MainTabRow(horizontalPadding: 8)
            MainTabRow(horizontalPadding: 6).fontWidth(.condensed)
        }
    }
}

// 每种候选布局独立匹配几何位置，避免 ViewThatFits 测量时同一标签有多个来源。
private struct MainTabRow: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var tabFrames
    let horizontalPadding: CGFloat

    var body: some View {
        HStack(spacing: 6) {
            tabButton(.dependencies, "puzzlepiece.extension", L10n.t("tabs.dependencies"))
            tabButton(.devices, "externaldrive", L10n.t("tabs.devices"))
            if model.hasGuide {
                tabButton(.help, "questionmark.circle", L10n.t("tabs.help"))
            }
            tabButton(.settings, "gearshape", L10n.t("tabs.settings"))
        }
        .fixedSize()
        .background {
            // 普通标签共用一个胶囊；只有进出皮肤页时才移除或插入它。
            if model.tab != .skins {
                Capsule()
                    .fill(Color.accentColor.opacity(0.16))
                    .matchedGeometryEffect(id: model.tab, in: tabFrames, isSource: false)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: model.tab)
    }

    private func tabButton(_ tab: AppTab, _ icon: String, _ title: String) -> some View {
        Button {
            guard model.tab != tab else { return }
            model.setTab(tab)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
            .foregroundStyle(model.tab == tab ? Color.accentColor : Color.primary.opacity(0.75))
        }
        .buttonStyle(.plain)
        .matchedGeometryEffect(id: tab, in: tabFrames)
        .accessibilityAddTraits(model.tab == tab ? .isSelected : [])
    }
}

/// 确认层盖住整窗。灰底按下时拖动窗口，卡片按钮在更上层，不会跟着被拖。
private struct WindowMoveScrim: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowMoveScrimView {
        WindowMoveScrimView()
    }

    func updateNSView(_ nsView: WindowMoveScrimView, context: Context) {}
}

private final class WindowMoveScrimView: NSView {
    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}
