import AppKit
import AVFoundation
import AVKit
import Combine
import SwiftUI

// 正文行可以随时卸载。播放状态、焦点与 AVFoundation 监听均由会话持有。
@MainActor @Observable
final class HelpMovie {
    enum Phase { case poster, playing, paused, ended }
    enum Presentation { case inline, floating, audioOnly, fullScreen }
    enum Visibility: Equatable {
        case outside, partial, visible

        init(size: CGSize, viewport: CGRect?) {
            guard let viewport else { self = .visible; return }
            guard size.height > 0, size.width > 0 else { self = .outside; return }
            let rect = CGRect(origin: .zero, size: size).intersection(viewport)
            let fraction = rect.isNull ? 0 : rect.width * rect.height / (size.width * size.height)
            self = fraction < 0.15 ? .outside : (fraction >= 0.60 ? .visible : .partial)
        }
    }

    private(set) var presentation = Presentation.inline
    private(set) var visibility = Visibility.outside

    var shouldFloat: Bool {
        phase == .playing && presentation == .inline && visibility == .outside
    }

    func updateVisibility(_ value: Visibility) {
        visibility = value
        if value == .visible, presentation != .fullScreen { presentation = .inline }
    }

    func setFullScreen(_ fullScreen: Bool) {
        if fullScreen { presentation = .fullScreen }
        else if presentation == .fullScreen { presentation = .inline }
    }

    // 延迟任务挂在手册视口而不是正文行；换章卸载原行时仍可浮起，离开手册则取消。
    func floatIfNeeded() async {
        guard shouldFloat else { return }
        do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
        if shouldFloat, !Task.isCancelled { presentation = .floating }
    }

    func listenOnly() {
        if presentation == .floating { presentation = .audioOnly }
    }

    static let defaultVolume: Float = 0.35

    let url: URL
    let player: AVPlayer
    let poster: NSImage?
    private let focus: HelpPlaybackFocus
    private(set) var phase = Phase.poster
    private(set) var duration: TimeInterval = 0
    private(set) var position: TimeInterval = 0
    @ObservationIgnored private var observers = Set<AnyCancellable>()
    @ObservationIgnored private var clockObserver: AnyCancellable?

    init(url: URL, focus: HelpPlaybackFocus) {
        self.url = url
        self.focus = focus
        player = AVPlayer()
        player.volume = Self.defaultVolume
        player.actionAtItemEnd = .pause
        poster = NSImage(contentsOf: url.deletingPathExtension().appendingPathExtension("jpg"))
        loadItem()
    }

    private func loadItem() {
        observers.removeAll()
        let asset = AVURLAsset(url: url, options: [
            AVURLAssetReferenceRestrictionsKey: AVAssetReferenceRestrictions.forbidAll.rawValue
        ])
        let item = AVPlayerItem(asset: asset)
        player.replaceCurrentItem(with: item)
        item.publisher(for: \.duration).receive(on: DispatchQueue.main).sink { [weak self] time in
            if time.isNumeric { self?.duration = time.seconds }
        }.store(in: &observers)
        item.publisher(for: \.status).receive(on: DispatchQueue.main).sink { [weak self] status in
            if status == .failed { self?.stop() }
        }.store(in: &observers)
        let center = NotificationCenter.default
        center.publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification, object: item)
            .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.stop() }
            .store(in: &observers)
        center.publisher(for: AVPlayerItem.didPlayToEndTimeNotification, object: item)
            .receive(on: DispatchQueue.main).sink { [weak self] _ in
                guard let self, focus.movie === self else { return }
                relinquishFocus()
                phase = .ended
            }.store(in: &observers)
    }

    func stop() {
        // 停止或失败时丢弃播放项，不向尚在准备或已经失败的项目发起异步 seek。
        // 换掉项目后再清除 AVPlayer 的待播放速率；下一次点击封面会从头加载。
        observers.removeAll()
        player.replaceCurrentItem(with: nil)
        relinquishFocus()
        phase = .poster
        position = 0
    }

    func relinquishFocus() {
        pause()
        if presentation != .fullScreen { presentation = .inline }
        if focus.movie === self { focus.movie = nil }
    }

    private func pause() {
        player.pause()
        clockObserver = nil
        if phase == .playing { phase = .paused }
    }

    func toggle() {
        if phase == .playing {
            pause()
            return
        }
        if player.currentItem == nil { loadItem() }
        if phase == .ended { seek(to: 0) }
        focus.activate(self)
        phase = .playing
        let token = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 10),
                                                   queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                if time.isNumeric, self?.phase == .playing { self?.position = time.seconds }
            }
        }
        clockObserver = AnyCancellable { [player] in player.removeTimeObserver(token) }
        player.play()
    }

    func seek(to seconds: TimeInterval) {
        guard seconds.isFinite else { return }
        position = min(duration, max(0, seconds))
        if phase == .ended { phase = .paused }
        player.seek(to: CMTime(seconds: position, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    static func clock(_ time: TimeInterval) -> String {
        let seconds = Int(time)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

/// 只观察实际承载手册的窗口。托盘抢走键盘焦点、全屏遮住主窗口都不等于收起窗口。
struct HelpVideoWindow: NSViewRepresentable {
    @Binding var visible: Bool

    func makeNSView(context: Context) -> Marker {
        let marker = Marker()
        marker.update = { visible = $0 }
        return marker
    }

    func updateNSView(_ nsView: Marker, context: Context) {}

    final class Marker: NSView {
        var update: ((Bool) -> Void)?
        private var observation: AnyCancellable?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observation = nil
            guard let window else { return }
            let center = NotificationCenter.default
            // 窗口已经被完全遮挡时 orderOut 不会再改变 occlusionState。
            let events = Publishers.MergeMany([
                center.publisher(for: NSWindow.didMiniaturizeNotification, object: window),
                center.publisher(for: NSWindow.didDeminiaturizeNotification, object: window),
                center.publisher(for: NSWindow.didChangeOcclusionStateNotification, object: window),
                center.publisher(for: NSApplication.didHideNotification),
                center.publisher(for: NSApplication.didUnhideNotification)
            ])
            observation = window.publisher(for: \.isVisible).map { _ in () }
                .merge(with: events.map { _ in () })
                .receive(on: DispatchQueue.main)
                .sink { [weak self] in
                    guard let self, let window = self.window else { return }
                    update?(window.isVisible && !window.isMiniaturized && !NSApp.isHidden)
                }
        }
    }
}

extension EnvironmentValues {
    @Entry var helpVideoWindowVisible = true
}

struct HelpVideoView: View {
    let url: URL
    @Environment(HelpGuideAudio.self) private var audio: HelpGuideAudio?
    @Environment(\.helpVideoWindowVisible) private var windowVisible
    @State private var movie: HelpMovie?

    var body: some View {
        Color.black
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .frame(maxWidth: HelpImageLayout.filmWidth)
            .overlay {
                if let movie, windowVisible {
                    HelpCinema(onActiveChange: { movie.setFullScreen(!$0) }) { screen in
                        if screen.active && (screen.fullScreen || movie.presentation == .inline) {
                            HelpMovieStage(movie: movie, screen: screen)
                                .onChange(of: movie.phase) {
                                    if screen.fullScreen, movie.phase == .poster { screen.toggle() }
                                }
                        }
                    }
                    // 浮起后仍保留等大的测量面，不能跟着 AVPlayerView 一起卸载。
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onGeometryChange(for: HelpMovie.Visibility.self) { proxy in
                        .init(size: proxy.size, viewport: proxy.bounds(of: .scrollView))
                    } action: { movie.updateVisibility($0) }
                    .onDisappear {
                        movie.updateVisibility(.outside)
                        movie.setFullScreen(false)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .onAppear {
                movie = audio?.movie(for: url) ?? HelpMovie(url: url, focus: HelpPlaybackFocus())
            }
            .onDisappear {
                if audio == nil { movie?.stop() }
                movie = nil
            }
    }
}

/// 只覆盖正文视口。任务与可见手册同寿命，不为背景音频创建额外窗口。
struct HelpMovieOverlay: View {
    let movie: HelpMovie
    let returnToVideo: () -> Void
    @State private var hovering = false
    @FocusState private var focused: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let width = min(320, proxy.size.width - 32, (proxy.size.height - 32) * 16 / 9)
            if movie.presentation == .floating, width > 0 {
                HelpMoviePlayer(player: movie.player)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .frame(width: width, height: width * 9 / 16)
                    .background(.black)
                    .overlay(alignment: .topTrailing) { controls }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.18)) }
                    .shadow(color: .black.opacity(0.26), radius: 8, y: 3)
                    .contentShape(Rectangle())
                    .onHover { hovering = $0 }
                    .onDisappear { hovering = false }
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
        }
        .task(id: movie.shouldFloat) { await movie.floatIfNeeded() }
    }

    private var controls: some View {
        let playing = movie.phase == .playing
        let show = hovering || focused || voiceOver || !playing
        return HStack(spacing: 1) {
            button(playing ? "pause.fill" : "play.fill", playing ? "help.radioPause" : "help.radioResume", movie.toggle)
            button("arrow.up.backward.square", "help.videoReturn", returnToVideo)
            button("headphones", "help.videoAudioOnly", movie.listenOnly)
            button("xmark", "help.videoStop", movie.stop)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .font(.system(size: 13, weight: .medium))
        .background(.black.opacity(0.65), in: Capsule())
        .padding(8)
        .focused($focused)
        .opacity(show ? 1 : 0.001)
        .allowsHitTesting(show)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: show)
    }

    private func button(_ symbol: String, _ key: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 30, height: 30).contentShape(Rectangle())
        }
        .accessibilityLabel(L10n.t(key))
    }
}

private struct HelpMovieStage: View {
    let movie: HelpMovie
    let screen: HelpSongScreen

    var body: some View {
        ZStack {
            HelpMoviePlayer(player: movie.player)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            if movie.phase == .poster {
                cover
            } else {
                HelpMovieControls(movie: movie, screen: screen)
            }
            if movie.phase == .poster || movie.phase == .ended {
                playButton(replay: movie.phase == .ended)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
    }

    private var cover: some View {
        Color.black.overlay {
            if let poster = movie.poster {
                Image(nsImage: poster).resizable().scaledToFit().accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if movie.duration > 0 {
                Text(verbatim: HelpMovie.clock(movie.duration))
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 5))
                    .padding(12)
            }
        }
    }

    private func playButton(replay: Bool) -> some View {
        Button(action: movie.toggle) {
            Image(systemName: replay ? "arrow.counterclockwise" : "play.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.white)
                .offset(x: replay ? 0 : 2)
                .frame(width: 64, height: 64)
                .background(.ultraThinMaterial, in: Circle())
                .environment(\.colorScheme, .dark)
                .overlay { Circle().strokeBorder(.white.opacity(0.28)) }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.t("help.radioPlay"))
        .accessibilityIdentifier(replay ? "help.videoReplay" : "help.videoPlay")
    }
}

private struct HelpMovieControls: View {
    let movie: HelpMovie
    let screen: HelpSongScreen
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @FocusState private var focused: Bool
    @State private var lastActivity: Date? = .now
    @State private var overBar = false
    @State private var hoverFraction: Double?
    @GestureState private var dragFraction: Double?
    @State private var overVolume = false
    @State private var adjustingVolume = false
    @State private var muted = false
    @State private var volume = HelpMovie.defaultVolume

    private var playing: Bool { movie.phase == .playing }
    private var showsVolume: Bool { overVolume || adjustingVolume || voiceOver || focused }
    private var displayedTime: TimeInterval { dragFraction.map { $0 * movie.duration } ?? movie.position }
    private var visible: Bool {
        !playing || lastActivity != nil || overBar || dragFraction != nil || adjustingVolume || focused || voiceOver
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear.contentShape(Rectangle())
                .onTapGesture(count: 2, perform: screen.toggle)
                .onTapGesture(perform: movie.toggle)
                .accessibilityHidden(true)
            bar
                .contentShape(Rectangle())
                .onHover { overBar = $0 }
                .focused($focused)
                .opacity(visible ? 1 : 0)
                .allowsHitTesting(visible)
                .animation(reduceMotion ? nil : .easeOut(duration: visible ? 0.12 : 0.24), value: visible)
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active: lastActivity = .now
            case .ended: lastActivity = nil
            }
        }
        .onChange(of: playing) { lastActivity = .now }
        .task(id: lastActivity) {
            guard playing, lastActivity != nil else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { lastActivity = nil }
        }
        .onReceive(movie.player.publisher(for: \.isMuted)) { muted = $0 }
        .onReceive(movie.player.publisher(for: \.volume)) { volume = $0 }
    }

    private var bar: some View {
        let current = HelpMovie.clock(displayedTime)
        let total = HelpMovie.clock(movie.duration)
        return VStack(spacing: 0) {
            progress
            HStack(spacing: 4) {
                Button(action: movie.toggle) {
                    Image(systemName: playing ? "pause.fill" : "play.fill")
                        .frame(width: 30, height: 30).contentShape(Rectangle())
                }
                .accessibilityLabel(L10n.t(playing ? "help.radioPause" : "help.radioPlay"))
                sound
                Text(verbatim: "\(current) / \(total)")
                    .font(.system(size: screen.fullScreen ? 14 : 11, weight: .medium).monospacedDigit())
                    .lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                screen.button
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: showsVolume)
            .padding(.bottom, screen.fullScreen ? 10 : 0)
        }
        .buttonStyle(.plain)
        .font(.system(size: screen.fullScreen ? 19 : 14, weight: .medium))
        .foregroundStyle(.white)
        .padding(.horizontal, screen.fullScreen ? 24 : 12)
        .background(LinearGradient(colors: [.clear, .black.opacity(0.18), .black.opacity(0.56)],
                                   startPoint: .top, endPoint: .bottom))
    }

    // 悬停只显示时间，拖动时才移动进度手柄；松开后只向播放器发出一次跳转。
    private var progress: some View {
        let duration = max(0.01, movie.duration)
        let time = displayedTime
        let preview = dragFraction ?? hoverFraction
        let hitHeight: CGFloat = screen.fullScreen ? 20 : 14
        let thickness: CGFloat = screen.fullScreen ? 3 : 2
        let diameter: CGFloat = screen.fullScreen ? 12 : 9
        return GeometryReader { proxy in
            let width = max(1, proxy.size.width)
            let x = width * min(1, max(0, time / duration))
            let fraction: (CGFloat) -> Double = { min(1, max(0, $0 / width)) }
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.34))
                Capsule().fill(.white).frame(width: x)
            }
            .frame(height: preview == nil ? thickness : thickness + 2)
            .overlay(alignment: .leading) {
                if preview != nil {
                    Circle().fill(.white).frame(width: diameter, height: diameter)
                        .offset(x: x - diameter / 2)
                }
            }
            .frame(height: hitHeight)
            .overlay(alignment: .topLeading) {
                if let preview {
                    timeBubble(fraction: preview, width: width)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case let .active(location): hoverFraction = fraction(location.x)
                case .ended: hoverFraction = nil
                }
            }
            .gesture(DragGesture(minimumDistance: 0)
                .updating($dragFraction) { event, value, _ in value = fraction(event.location.x) }
                .onEnded { event in
                    movie.seek(to: fraction(event.location.x) * movie.duration)
                    lastActivity = .now
                })
        }
        .frame(height: hitHeight)
        .disabled(movie.duration <= 0)
        .accessibilityRepresentation {
            Slider(value: Binding(get: { time }, set: movie.seek), in: 0...duration) {
                Text(L10n.t("help.radioPosition"))
            }
            .accessibilityValue(HelpMovie.clock(time) + " / " + HelpMovie.clock(duration))
        }
    }

    private func timeBubble(fraction: Double, width: CGFloat) -> some View {
        let bubbleWidth: CGFloat = screen.fullScreen ? 64 : 54
        let left = min(max(0, width - bubbleWidth), max(0, width * fraction - bubbleWidth / 2))
        return Text(verbatim: HelpMovie.clock(fraction * movie.duration))
            .font(.system(size: screen.fullScreen ? 14 : 11, weight: .medium).monospacedDigit())
            .lineLimit(1)
            .frame(width: bubbleWidth)
            .padding(.vertical, 4)
            .fixedSize()
            .background(.ultraThinMaterial, in: Capsule())
            .environment(\.colorScheme, .dark)
            .overlay { Capsule().strokeBorder(.white.opacity(0.14)) }
            .offset(x: left, y: screen.fullScreen ? -32 : -26)
    }

    private var sound: some View {
        let silent = muted || volume == 0
        return HStack(spacing: 0) {
            Button {
                if volume == 0 { movie.player.volume = HelpMovie.defaultVolume }
                movie.player.isMuted = !silent
            } label: {
                Image(systemName: silent ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .frame(width: 30, height: 30).contentShape(Rectangle())
            }
            .accessibilityLabel(L10n.t("help.radioVolume"))
            .accessibilityValue(Text(silent ? Float(0) : volume, format: .percent.precision(.fractionLength(0))))
            if showsVolume {
                Slider(value: Binding(get: { muted ? 0 : volume }, set: { level in
                    movie.player.volume = level
                    movie.player.isMuted = false
                }), in: 0...1, onEditingChanged: { adjustingVolume = $0 }) {
                    Text(L10n.t("help.radioVolume"))
                }
                .labelsHidden().controlSize(screen.fullScreen ? .small : .mini)
                .frame(minWidth: 36, maxWidth: screen.fullScreen ? 90 : 64)
                .tint(.white)
                .padding(.horizontal, 4)
                .environment(\.colorScheme, .dark)
                .transition(.opacity.combined(with: .scale(scale: 0.85, anchor: .leading)))
            }
        }
        .contentShape(Rectangle())
        .onHover { overVolume = $0 }
    }
}

// 只让 AVKit 绘制画面；内嵌和全屏都由 SwiftUI 提供同一套贴底按钮。
private struct HelpMoviePlayer: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> HelpMoviePlayerView {
        let view = HelpMoviePlayerView()
        view.controlsStyle = .none
        view.showsFullScreenToggleButton = false
        view.videoGravity = .resizeAspect
        view.speeds = []
        return view
    }

    func updateNSView(_ view: HelpMoviePlayerView, context: Context) {
        if view.player !== player { view.player = player }
    }

    static func dismantleNSView(_ view: HelpMoviePlayerView, coordinator: ()) {
        // 内嵌、小窗和全屏切换时仅解绑画面，不改变播放状态。
        view.player = nil
    }
}

private final class HelpMoviePlayerView: AVPlayerView {
    // 垂直滚动和零位移的触控板起止帧交给正文，不改变影片进度。
    private func scrollsArticle(_ event: NSEvent) -> Bool {
        event.scrollingDeltaY != 0 || event.scrollingDeltaX == 0
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if let event = NSApp.currentEvent, event.type == .scrollWheel, scrollsArticle(event) {
            return nil
        }
        return super.hitTest(point)
    }

    override func scrollWheel(with event: NSEvent) {
        guard scrollsArticle(event) else {
            super.scrollWheel(with: event)
            return
        }
        (enclosingScrollView ?? nextResponder)?.scrollWheel(with: event)
    }
}
