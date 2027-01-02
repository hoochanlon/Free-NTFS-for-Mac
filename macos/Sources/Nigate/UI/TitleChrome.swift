import SwiftUI
import AppKit

struct TitleChrome: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            NigateTitle { Task { await model.checkUpdates() } }
                .updatePanelSource()
            UpdateIndicator(updates: model.updates)
            Spacer()
            // 交互区必须禁止“标题栏拖窗口”，否则状态刷新后系统拖拽热区会吞掉点击。
            ChromeButtonRow {
                iconButton(
                    "cup.and.saucer.fill",
                    SleepChrome.title(model.settings.sleepMode),
                    active: model.settings.sleepMode != .off,
                    tint: SleepChrome.tint(model.settings.sleepMode)
                ) {
                    model.cycleSleep()
                }
                .disabled(model.protectLocked)

                ChromeProtectButton()

                iconButton("power", L10n.t("menu.quit"), active: model.quitConfirmOpen, tint: Palette.error) {
                    model.requestQuit()
                }

                iconButton("heart.fill", L10n.t("support.title"), active: model.supportOpen, tint: Palette.heart) {
                    model.supportOpen = true
                }

                if model.hasSkins {
                    ChromeSkinsButton {
                        model.setTab(.skins)
                    }
                }

                iconButton("info.circle", L10n.t("app.about"), active: model.aboutOpen, tint: Palette.about) {
                    model.aboutOpen = true
                }

                ChromeThemeButton()
            }
            .background(TitleBarClickThroughFix())
        }
        .padding(.leading, 78)
        .padding(.trailing, 18)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private func iconButton(_ system: String, _ title: String, active: Bool, tint: Color, action: @escaping () -> Void) -> some View {
        ChromeIconButton(system: system, title: title, active: active, tint: tint, action: action)
    }
}

extension Image {
    static func nigateIcon(_ name: String, fallback: String) -> Image {
        guard let url = Bundle.module.url(forResource: name, withExtension: "svg", subdirectory: "Icons"),
              let image = NSImage(contentsOf: url) else { return Image(systemName: fallback) }
        image.isTemplate = true
        return Image(nsImage: image).renderingMode(.template)
    }
}

struct ChromeSkinsButton: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let action: () -> Void

    private static let eye = Image.nigateIcon("cyber-eye", fallback: "eye")
    private static let shirt = Image.nigateIcon("skin", fallback: "tshirt")

    private var icon: some View {
        (model.hasGuide ? Self.eye : Self.shirt).resizable().scaledToFit().frame(width: 17, height: 17)
    }

    private var shirtGradient: LinearGradient {
        let dark = colorScheme == .dark
        let mint = dark ? Color(red: 0.31, green: 0.96, blue: 0.76) : Color(red: 0, green: 0.63, blue: 0.46)
        let lake = dark ? Color(red: 0.12, green: 0.72, blue: 1) : Color(red: 0, green: 0.50, blue: 0.88)
        let indigo = dark ? Color(red: 0.47, green: 0.49, blue: 1) : Color(red: 0.24, green: 0.22, blue: 0.75)
        // 在 17 pt 的图标内保留三段色块，仅在交界处做窄过渡。
        return LinearGradient(stops: [
            .init(color: mint, location: 0.34),
            .init(color: lake, location: 0.39),
            .init(color: lake, location: 0.58),
            .init(color: indigo, location: 0.63)
        ], startPoint: UnitPoint(x: 0.3, y: 0), endPoint: UnitPoint(x: 0.7, y: 1))
    }

    private func neonIcon(lit: Bool) -> some View {
        let cyan = Color(red: 0, green: 0.94, blue: 1)
        let pink = Color(red: 1, green: 0.08, blue: 0.76)
        return icon
            .foregroundStyle(LinearGradient(
                colors: [cyan, Color(red: 0.51, green: 0.32, blue: 1), pink],
                startPoint: .leading, endPoint: .trailing
            ))
            .shadow(color: cyan.opacity(lit ? 0.95 : 0.15), radius: 2, x: -2)
            .shadow(color: pink.opacity(lit ? 0.85 : 0.15), radius: 3, x: 2)
            .opacity(lit ? 1 : 0.55)
    }

    var body: some View {
        let active = model.tab == .skins
        let title = L10n.t("skin.title")

        Button(action: action) {
            Group {
                if !active {
                    icon.foregroundStyle(Color.primary.opacity(0.7))
                } else if !model.hasGuide {
                    icon.foregroundStyle(shirtGradient)
                } else if reduceMotion {
                    neonIcon(lit: true)
                } else {
                    // 模拟交换机端口收发：两次短闪、稍停、一次长闪，直接切换亮度。
                    TimelineView(.periodic(from: .now, by: 0.1)) { context in
                        let tick = Int(context.date.timeIntervalSinceReferenceDate * 10) % 12
                        neonIcon(lit: tick == 0 || tick == 2 || tick == 7 || tick == 8)
                    }
                }
            }
            .frame(width: 22, height: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

enum SleepChrome {
    static func title(_ mode: SleepMode) -> String {
        switch mode {
        case .off: return L10n.t("titleBar.preventSleepOff")
        case .always: return L10n.t("titleBar.preventSleepAlways")
        case .smart: return L10n.t("titleBar.preventSleepSmart")
        }
    }

    static func tint(_ mode: SleepMode) -> Color {
        switch mode {
        case .off: return .secondary
        case .always: return Palette.coffee
        case .smart: return Palette.smart
        }
    }
}

struct LiteWordmark: View {
    @Environment(\.colorScheme) private var colorScheme

    private var tint: Color {
        switch colorScheme {
        case .dark: Color(red: 45 / 255, green: 212 / 255, blue: 191 / 255)
        default: Color(red: 15 / 255, green: 129 / 255, blue: 120 / 255)
        }
    }

    var body: some View {
        if let logo = Self.logo {
            Image(nsImage: logo)
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .foregroundStyle(tint)
                .accessibilityLabel(Text(verbatim: "Lite"))
        }
    }

    private static let logo: NSImage? = {
        guard let url = Bundle.module.url(forResource: "lite", withExtension: "svg", subdirectory: "Icons"),
              let loaded = NSImage(contentsOf: url) else { return nil }
        let image = loaded.copy() as? NSImage ?? loaded
        image.isTemplate = true
        return image
    }()
}

/// 图标与可选的「Nigate」文字共用渐变，只有图标响应长按。
struct NigateTitle: View {
    // 与 AppIcons/nigate.svg 和 nigate-lite.svg 的图标主色一致。
    private static let fullLogoColor = Color(red: 225 / 255, green: 22 / 255, blue: 22 / 255)
    private static let liteLogoColor = Color(red: 0, green: 154 / 255, blue: 174 / 255)

    @EnvironmentObject private var model: AppModel
    @State private var isFadingOnHold = false
    @State private var highlightUntil: ContinuousClock.Instant?

    let checkUpdates: () -> Void

    var body: some View {
        let highlighted = isFadingOnHold || model.isCheckingUpdates || highlightUntil != nil
        let highlightColor = model.hasGuide ? Self.fullLogoColor : Self.liteLogoColor
        let highlightText = highlighted && NigateBuildConfig.highlightNigateTextOnUpdate
        HStack(spacing: 10) {
            mark
                .foregroundStyle(highlighted ? highlightColor : Color.primary.opacity(0.78))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: "Nigate")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(highlightText ? highlightColor : Color.primary)
                if !model.hasGuide {
                    LiteWordmark()
                        .frame(width: 25, height: 13)
                        .offset(y: -3)
                }
                Text(verbatim: "（Free NTFS for Mac）")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(.secondary)
            }
        }
        .animation(isFadingOnHold ? .linear(duration: LogoHoldTracker.fadeDuration) : .easeOut(duration: 0.2), value: highlighted)
        .onReceive(model.$isCheckingUpdates) { checking in
            // 即使同一帧内收到结果，也让渐变完成，不延迟实际检查结果。
            if checking { highlightUntil = .now + .milliseconds(300) }
        }
        .task(id: highlightUntil) {
            guard let deadline = highlightUntil else { return }
            do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
            highlightUntil = nil
        }
    }

    @ViewBuilder
    private var mark: some View {
        if let logo = Self.nigateLogo {
            Image(nsImage: logo)
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: 22, height: 22)
                .overlay {
                    LogoHoldTracker(onFadeChanged: { isFadingOnHold = $0 }, onLongPress: checkUpdates)
                }
                .accessibilityLabel(L10n.t("about.checkUpdates"))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { checkUpdates() }
        }
    }

    private static let nigateLogo: NSImage? = {
        guard let url = Bundle.module.url(forResource: "AppIcon-white", withExtension: "icns", subdirectory: "AppIcons"),
              let loaded = NSImage(contentsOf: url) else { return nil }
        let image = loaded.copy() as? NSImage ?? loaded
        image.isTemplate = true
        return image
    }()
}

/// 标题栏和托盘共用同一套手势与保护状态。
struct ChromeProtectButton: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var dragPosition: CGFloat?

    var body: some View {
        let locked = model.protectLocked
        Group {
            switch model.settings.protectInteractionMode {
            case .longPress:
                shield(locked: locked)
                    .gesture(LongPressGesture(minimumDuration: 3).onEnded { _ in model.toggleProtect() })
            case .swipe:
                slider(locked: locked)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.t("app.protect"))
        .accessibilityValue(L10n.t(locked ? "app.protectLocked" : "app.protectUnlocked"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.toggleProtect() }
    }

    private func shield(locked: Bool) -> some View {
        Image(systemName: locked ? "lock.shield.fill" : "lock.shield")
            .foregroundStyle(locked ? Palette.success : Color.primary.opacity(0.7))
            .frame(width: 22, height: 22)
            .contentShape(Rectangle())
    }

    private func slider(locked: Bool) -> some View {
        let x = dragPosition ?? (locked ? ProtectSlide.travel : 0)
        let progress = x / ProtectSlide.travel
        let drag = DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .updating($dragPosition) { value, position, _ in
                position = ProtectSlide(locked: locked, translation: value.translation).position
            }
            .onEnded { value in
                guard model.settings.protectInteractionMode == .swipe, model.protectLocked == locked,
                      ProtectSlide(locked: locked, translation: value.translation).isComplete else { return }
                model.toggleProtect()
            }

        return ZStack(alignment: .leading) {
            Capsule().fill(Color.primary.opacity(0.08))
            Capsule().fill(Palette.success.opacity(0.20 * Double(progress)))
            Image(systemName: locked ? "chevron.left.2" : "chevron.right.2")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
                .opacity(Double(locked ? progress : 1 - progress))
                .frame(width: 22)
                .offset(x: locked ? 0 : ProtectSlide.travel)
            // 仅盾牌可以起拖；使用固定坐标系，避免滑块自身位移影响拖动距离。
            shield(locked: locked)
                .background(Circle().fill(.regularMaterial).padding(1))
                .gesture(drag)
                .offset(x: x)
                .animation(reduceMotion || dragPosition != nil ? nil : .easeOut(duration: 0.16), value: x)
        }
        .frame(width: 22 + ProtectSlide.travel, height: 22)
    }
}

struct ProtectSlide {
    static let travel: CGFloat = 34
    let position: CGFloat
    let isComplete: Bool

    init(locked: Bool, translation: CGSize) {
        // 以松手时的实际位移为准，反向、纵向拖动或拖回起点都不切换状态。
        let distance = locked ? -translation.width : translation.width
        let offset = abs(translation.height) <= 16 ? min(Self.travel, max(0, distance)) : 0
        position = locked ? Self.travel - offset : offset
        isComplete = offset >= Self.travel - 4
    }
}

/// 浅色显示月亮、深色显示太阳。标题栏 / 托盘共用。
struct ChromeThemeButton: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Button {
            model.toggleTheme()
        } label: {
            Image(systemName: model.settings.themeIsLight ? "moon.fill" : "sun.max.fill")
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 22pt 线性图标。标题栏 / 托盘共用。
struct ChromeIconButton: View {
    let system: String
    let title: String
    var active: Bool
    var tint: Color
    var spinning: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if spinning {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: system)
                        .foregroundStyle(active ? tint : Color.primary.opacity(0.7))
                }
            }
            .frame(width: 22, height: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 主界面和托盘只观察当前媒体和播放状态，不跟踪进度，空闲时不占位。
private struct ChromeButtonRow<Controls: View>: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder let controls: Controls

    var body: some View {
        let player = model.guideAudio?.activePlayer
        let movie = model.guideAudio?.activeMovie
        HStack(spacing: 14) {
            if let movie {
                ChromeMediaCapsule(playing: movie.phase == .playing, video: true,
                                   title: movie.url.deletingPathExtension().lastPathComponent,
                                   toggle: movie.toggle, stop: movie.stop)
                    .transition(.opacity)
            } else if let player, let track = player.currentTrack {
                ChromeMediaCapsule(playing: player.isPlaying, video: false, title: track.title + " · " + track.artist,
                                   toggle: player.toggle, stop: player.stop)
                    .transition(.opacity)
            }
            controls
        }
        .animation(reduceMotion ? nil : PopupMotion.animation, value: player != nil || movie != nil)
    }
}

private struct ChromeMediaCapsule: View {
    let playing: Bool
    let video: Bool
    let title: String
    let toggle: () -> Void
    let stop: () -> Void
    @State private var overClose = false

    private static let pause = Image.nigateIcon("music-pause", fallback: "pause.fill")
    private static let play = Image.nigateIcon("music-play", fallback: "play.fill")
    private static let videoPause = Image.nigateIcon("video-pause", fallback: "pause.fill")
    private static let videoPlay = Image.nigateIcon("video-play", fallback: "play.fill")

    private var icon: Image {
        if video { return playing ? Self.videoPause : Self.videoPlay }
        return playing ? Self.pause : Self.play
    }

    var body: some View {
        let action = L10n.t(playing ? "help.radioPause" : "help.radioResume")
        let close = L10n.t(video ? "help.videoStop" : "help.radioStop")
        HStack(spacing: 2) {
            Button(action: toggle) {
                icon
                    .resizable().scaledToFit()
                    .frame(width: 18, height: 18)
                    .foregroundStyle(playing ? Color.indigo : .secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(verbatim: action + " · " + title))

            Button(action: stop) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(overClose ? Palette.error : .secondary)
                    .frame(width: 20, height: 22)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(verbatim: close))
            .onHover { overClose = $0 }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 3)
        .background(playing ? Color.indigo.opacity(0.13) : Color.primary.opacity(0.07), in: Capsule())
    }
}

/// 托盘仍将状态放在功能图标下方。
struct ChromeControls<Controls: View>: View {
    @EnvironmentObject private var model: AppModel
    @ViewBuilder let controls: Controls

    var body: some View {
        VStack(spacing: 4) {
            ChromeButtonRow { controls }
            Group {
                if let notice = model.trayDisconnects.current {
                    HStack(spacing: 6) {
                        Image(systemName: "externaldrive.badge.xmark")
                            .foregroundStyle(notice.iconTint)
                            .accessibilityHidden(true)
                        Text(verbatim: notice.text)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .font(.caption.weight(.medium))
                } else if let hint = model.progressHint {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.8)
                            .frame(width: 14, height: 14)
                        Text(hint)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                } else {
                    ChromeStatus(compact: true)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 14)
        }
    }
}

struct ChromeStatus: View {
    @EnvironmentObject private var model: AppModel
    let compact: Bool

    var body: some View {
        if model.dependencies.isProbed, !model.missingMountDependencies, model.deviceListAppearance == .cards {
            ChromeStatusRows(
                counts: .tally(model.devices),
                activity: model.fleetActivity,
                pulse: true,
                compact: compact
            )
        } else {
            HStack(spacing: 6) {
                Circle()
                    .fill(model.dependencies.isProbed && model.missingMountDependencies ? Palette.error : Color.secondary)
                    .frame(width: 8, height: 8)
                Text(model.statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(minHeight: 14)
        }
    }
}

/// 与标题栏共用闪烁节奏。空闲时不创建时间线。
struct ActivityPulse<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let enabled: Bool
    let content: (Bool) -> Content

    var body: some View {
        if enabled && !reduceMotion {
            let interval: TimeInterval = 0.12
            TimelineView(.periodic(from: .now, by: interval)) { context in
                let tick = Int(context.date.timeIntervalSinceReferenceDate / interval)
                content(tick.isMultiple(of: 2))
            }
        } else {
            content(true)
        }
    }
}

struct ChromeStatusRows: View {
    let counts: DeviceFleetStatus.Counts
    let activity: DeviceFleetStatus.Activity
    let pulse: Bool
    let compact: Bool

    var body: some View {
        Group {
            if compact {
                // 托盘让卷状态自适应剩余宽度，活动变化不改变面板高度。
                HStack(spacing: 6) {
                    fittedRow(volumeCounts)
                    Divider().frame(height: 10)
                    activityIndicator.fixedSize()
                }
                .frame(minHeight: 14)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 18) {
                        activityIndicator
                        volumeCounts(spacing: 14)
                    }
                    .fixedSize()
                    VStack(alignment: .trailing, spacing: 4) {
                        fittedRow(volumeCounts)
                            .frame(minHeight: 14)
                        activityIndicator
                            .frame(minHeight: 14)
                    }
                }
            }
        }
        .font(.caption)
        .monospacedDigit()
        .lineLimit(1)
    }

    private func fittedRow<Content: View>(_ row: (CGFloat) -> Content) -> some View {
        ViewThatFits(in: .horizontal) {
            row(14).fixedSize()
            row(6).fixedSize()
            row(6).fontWidth(.condensed).fixedSize()
        }
    }

    private func volumeCounts(spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(counts.rows, id: \.tone) { row in
                HStack(spacing: 4) {
                    FleetStatusDot(tone: row.tone)
                        .opacity(row.count == 0 ? 0.28 : 1)
                    Text(row.tone.label)
                        .foregroundStyle(.secondary)
                    Text(verbatim: String(row.count))
                        .fontWeight(.medium)
                        .fixedSize()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var activityIndicator: some View {
        ActivityPulse(enabled: pulse && activity.kind != .idle) { lit in
            activityRow(lit: lit)
        }
    }

    private func activityRow(lit: Bool) -> some View {
        fittedRow { spacing in
            HStack(spacing: spacing) {
                activityLabel("status.activeVolumeCount", count: activity.generalActivity,
                              symbol: "arrow.left.arrow.right", color: Palette.success, lit: lit)
                activityLabel("status.deletingVolumeCount", count: activity.deleting,
                              symbol: "delete.left", color: Palette.error, lit: lit)
            }
        }
    }

    @ViewBuilder
    private func activityLabel(_ key: String, count: Int, symbol: String, color: Color, lit: Bool) -> some View {
        let description = L10n.volumeActivity(key, count: count)
        let label = HStack(spacing: 4) {
            Image(systemName: symbol)
                .foregroundStyle(count > 0 ? color : Color.secondary)
                .opacity(count == 0 || lit ? 1 : 0.28)
                .accessibilityHidden(true)
            Text(verbatim: compact ? String(count) : description)
                .foregroundStyle(count > 0 ? Color.primary : Color.secondary)
        }
        .opacity(count > 0 ? 1 : 0.75)

        if compact {
            label
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: description))
        } else {
            label
        }
    }
}

private extension DeviceFleetStatus.Tone {
    var label: String {
        switch self {
        case .readOnly: L10n.t("devices.readOnly")
        case .unmounted: L10n.t("devices.unmounted")
        case .readWrite: L10n.t("devices.readWrite")
        }
    }
}

struct FleetStatusDot: View {
    let tone: DeviceFleetStatus.Tone

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .accessibilityHidden(true)
    }

    private var color: Color {
        switch tone {
        case .readWrite: Palette.success
        case .readOnly: Palette.warning
        case .unmounted: Self.unmounted
        }
    }

    /// 跟托盘圆点同一灰，不跟主题文字灰走，避免深色标题栏上发白。
    static let unmounted = Color(nsColor: .systemGray)
}

/// 只让图标接收首次按下，不把长按交给标题栏的窗口拖动处理。
private struct LogoHoldTracker: NSViewRepresentable {
    static let fadeDuration: TimeInterval = 1.5
    let onFadeChanged: (Bool) -> Void
    let onLongPress: () -> Void

    func makeNSView(context: Context) -> TrackingView { TrackingView() }

    func updateNSView(_ view: TrackingView, context: Context) {
        view.tracker = self
    }

    final class TrackingView: NSView {
        var tracker: LogoHoldTracker?
        private var origin = NSPoint.zero
        private var hold: Task<Void, Never>?

        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            cancelHold()
            origin = event.locationInWindow
            let fadeStart = ContinuousClock.now + .seconds(2)
            let deadline = fadeStart + .seconds(LogoHoldTracker.fadeDuration)
            hold = Task { [weak self] in
                do {
                    try await Task.sleep(until: fadeStart, clock: .continuous)
                    self?.tracker?.onFadeChanged(true)
                    try await Task.sleep(until: deadline, clock: .continuous)
                } catch { return }
                guard let self, !Task.isCancelled else { return }
                hold = nil
                tracker?.onFadeChanged(false)
                if window?.isVisible == true { tracker?.onLongPress() }
            }
        }

        override func mouseDragged(with event: NSEvent) {
            let point = event.locationInWindow
            if hypot(point.x - origin.x, point.y - origin.y) > 10 { cancelHold() }
        }

        override func mouseUp(with event: NSEvent) { cancelHold() }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            if newWindow == nil { cancelHold() }
            super.viewWillMove(toWindow: newWindow)
        }

        private func cancelHold() {
            guard let hold else { return }
            hold.cancel()
            self.hold = nil
            tracker?.onFadeChanged(false)
        }
    }
}

/// hiddenTitleBar 下，AppKit 会把标题区域当成拖拽窗口热区。
/// 在控件背后放一个 mouseDownCanMoveWindow=false 的 NSView，强制点击落到按钮而不是拖窗口。
struct TitleBarClickThroughFix: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        TitleBarNonDraggableView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

private final class TitleBarNonDraggableView: NSView {
    override var mouseDownCanMoveWindow: Bool { false }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        // 不绘制、不拦截 hit-test，只影响所在区域的 window-move 行为。
        wantsLayer = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
