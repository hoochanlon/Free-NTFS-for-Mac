import AppKit
import SwiftUI

/// 每个时间点是新画面完全出现的时刻；点击指示点和反向拖动时也落在同一帧。
enum HelpStayAtYourHouse {
    static let title = "I Really Want to Stay at Your House"
    static let artist = "Rosa Walton & Hallie Coggins"
    static let spotifyURL = URL(string: "https://open.spotify.com/track/42W7fJXB7razFefTxMSyYp")!
    static let caption = "{sf:music.note} \(title) · Cyberpunk: Edgerunners"
        + "\n[{icon:spotify} Spotify ↗](\(spotifyURL.absoluteString))"
        + "　[{icon:bilibili} Bilibili ↗](https://www.bilibili.com/video/BV1LB4y1E7iD/)"
    static var lyrics: HelpLyrics { HelpLyrics.load(title) }

    struct Scene: Sendable {
        let start: TimeInterval
        let path: String
        let zoom: CGFloat
        let pan: CGFloat

        init(_ start: TimeInterval, _ name: String, zoom: CGFloat = 0, pan: CGFloat = 0) {
            self.start = start
            path = "cyberpunk2027/figures/lucy-and-david/stay at your house/\(name).jpg"
            self.zoom = zoom
            self.pan = pan
        }
    }

    static let scenes = [
        Scene(0, "Under-The-Neon-Sky", zoom: 0.06),
        Scene(35, "Starlight-With-You", pan: 0.025),
        Scene(75.14, "Together-In-The-Night", zoom: -0.06),
        Scene(91.96, "To-The-Moon-With-You", zoom: 0.045),
        Scene(144.28, "The-Sun-Is-So-Hot-1", zoom: 0.018),
        Scene(175, "Watching-Earth-From-The-Moon", zoom: -0.035),
        Scene(204.59, "The-Light-Between-Us", pan: -0.025),
        Scene(224.83, "The-Sun-Is-So-Hot-2"),
        Scene(241.72, "The-Lone-Dreamer")
    ]

    struct Frame {
        let index: Int
        let scale: CGFloat
        let offset: CGFloat
        let blend: Double

        init(at time: TimeInterval, reduceMotion: Bool) {
            let i = scenes.lastIndex { $0.start <= time } ?? 0
            index = i
            let scene = scenes[i]
            guard !reduceMotion, i + 1 < scenes.count else {
                scale = 1
                offset = 0
                blend = 0
                return
            }
            let end = scenes[i + 1].start
            let progress = max(0, (time - scene.start) / (end - scene.start))
            scale = 1 + 2 * abs(scene.pan) + abs(scene.zoom) * (scene.zoom < 0 ? 1 - progress : progress)
            offset = scene.pan * (2 * progress - 1)
            let fade = max(0, 1 - (end - time) / 2.5)
            blend = fade * fade * (3 - 2 * fade)
        }
    }
}

private typealias House = HelpStayAtYourHouse

private struct HouseArtwork: View {
    let frame: House.Frame
    let fullScreen: Bool
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var images: [String: NSImage] = [:]

    var body: some View {
        GeometryReader { proxy in
            let paths = House.scenes.dropFirst(frame.index).prefix(2).map(\.path)
            let pixels = Int(ceil(proxy.size.width * displayScale * 1.06))
            ZStack {
                if let image = images[paths[0]] ?? images.values.first {
                    artwork(image, frame: frame, size: proxy.size)
                }
                if frame.blend > 0, paths.count == 2, let next = images[paths[1]] {
                    let start = House.scenes[frame.index + 1].start
                    artwork(next, frame: House.Frame(at: start, reduceMotion: reduceMotion), size: proxy.size)
                        .opacity(frame.blend)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
            .task(id: frame.index) {
                // 顺播复用上一段预取的下一帧，跳转则只解码目标和相邻画面。
                let missing = paths.filter { images[$0] == nil }
                let decoded = await HelpIntroImages.decode(missing, maxPixels: fullScreen ? min(4096, pixels) : 1120)
                guard !Task.isCancelled else { return }
                images = images.filter { paths.contains($0.key) }.merging(decoded) { old, _ in old }
            }
        }
        .accessibilityHidden(true)
    }

    private func artwork(_ image: NSImage, frame: House.Frame, size: CGSize) -> some View {
        Image(nsImage: image).resizable().scaledToFill()
            .frame(width: size.width, height: size.height)
            .scaleEffect(frame.scale)
            .offset(x: size.width * frame.offset)
    }
}

private struct HouseSubtitle: View {
    let time: TimeInterval
    let epilogue: String
    let finished: Bool
    let scrubbing: Bool
    let fontSize: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var lyrics: HelpLyrics?

    var body: some View {
        let index = finished ? nil : lyrics?.index(at: time)
        ZStack {
            if finished, !epilogue.isEmpty {
                Text(verbatim: epilogue)
                    .font(.system(size: fontSize * 0.88, weight: .medium, design: .serif))
                    .tracking(1.5)
                    .transition(.opacity)
            } else if let index, let lyrics {
                Text(verbatim: lyrics.lines[index].text)
                    .font(.system(size: fontSize, weight: .semibold))
                    .lineLimit(2)
                    .id(index)
                    .transition(.opacity)
            }
        }
        .minimumScaleFactor(0.7)
        .multilineTextAlignment(.center)
        .foregroundStyle(Color(red: 0.95, green: 0.97, blue: 1))
        .shadow(color: .black, radius: 3, y: 1)
        .shadow(color: .black.opacity(0.8), radius: 8)
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity)
        .onAppear { lyrics = House.lyrics }
        .animation(reduceMotion || scrubbing ? nil : .easeInOut(duration: 0.28), value: index)
        .animation(reduceMotion || scrubbing ? nil : .easeInOut(duration: 1.4).delay(finished ? 1 : 0), value: finished)
        .allowsHitTesting(false)
    }
}

struct HelpStayAtYourHouseCard: View {
    let player: HelpRadioPlayer
    let epilogue: String

    var body: some View {
        HelpSongCinema(player: player, controlsInset: 28) { screen in
            HousePlayer(player: player, epilogue: epilogue, screen: screen)
        }
    }
}

struct HelpSongScreen {
    let fullScreen: Bool
    let active: Bool
    let toggle: () -> Void

    @MainActor var button: some View {
        Button(action: toggle) {
            Image(systemName: fullScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                .frame(width: 30, height: 30).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.t(fullScreen ? "menu.exitFullScreen" : "menu.enterFullScreen"))
    }
}

struct HelpSongCinema<Content: View>: View {
    let player: HelpRadioPlayer
    let controlsInset: CGFloat
    let content: (HelpSongScreen) -> Content
    @State private var controlsInView = false

    var body: some View {
        HelpCinema(onActiveChange: { active in
            player.controlsVisible = controlsInView || !active
        }) { screen in
            if screen.fullScreen {
                content(screen)
            } else {
                content(screen)
                    .frame(maxWidth: HelpImageLayout.width)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .onAppear { player.loadAudio() }
                    .onGeometryChange(for: Bool.self) { [controlsInset] proxy in
                        guard let viewport = proxy.bounds(of: .scrollView) else { return true }
                        return viewport.contains(CGPoint(x: proxy.size.width / 2, y: proxy.size.height - controlsInset))
                    } action: { visible in
                        controlsInView = visible
                        player.controlsVisible = visible || !screen.active
                    }
                    .onDisappear { player.controlsVisible = false }
            }
        }
    }
}

// 歌词、幻灯片与电影共用同一个全屏入口；手册中的占位尺寸始终不变。
struct HelpCinema<Content: View>: View {
    private let content: (HelpSongScreen) -> Content
    private let onActiveChange: (Bool) -> Void
    @State private var cinema: NSView?

    init(onActiveChange: @escaping (Bool) -> Void = { _ in },
         @ViewBuilder content: @escaping (HelpSongScreen) -> Content) {
        self.onActiveChange = onActiveChange
        self.content = content
    }

    var body: some View {
        // 进入全屏会移除内嵌画面；只在整个影院离开手册时清理全屏窗口。
        ZStack {
            content(HelpSongScreen(fullScreen: false, active: cinema == nil, toggle: enterCinema))
        }
        .onChange(of: cinema == nil, initial: true) { _, active in onActiveChange(active) }
        .onDisappear(perform: exitCinema)
    }

    // 单独的宿主只放大画面，不改变手册窗口的布局，也不创建第二个播放器。
    private func enterCinema() {
        guard cinema == nil, let screen = NSApp.keyWindow?.screen ?? NSScreen.main else { return }
        let host = NSHostingView(rootView:
            content(HelpSongScreen(fullScreen: true, active: true, toggle: exitCinema))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.black)
                .onExitCommand(perform: exitCinema)
        )
        host.sizingOptions = []
        host.frame = screen.frame
        if host.enterFullScreenMode(screen, withOptions: [.fullScreenModeAllScreens: false]) {
            cinema = host
        }
    }

    private func exitCinema() {
        guard let view = cinema else { return }
        cinema = nil
        view.exitFullScreenMode(options: nil)
    }
}

private struct HousePlayer: View {
    @Bindable var player: HelpRadioPlayer
    let epilogue: String
    let screen: HelpSongScreen
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.openURL) private var openURL
    @State private var visible = false
    @State private var lastMove: Date?
    @State private var preview: TimeInterval?
    @State private var spotifyHover = false
    @State private var adjustingVolume = false
    @FocusState private var focused: Bool

    private static let icon = L10n.resource("Icons/spotify.svg").flatMap { NSImage(contentsOf: $0) }
    private static let ice = Color(red: 0.51, green: 0.91, blue: 1)
    private static let lilac = Color(red: 0.77, green: 0.65, blue: 1)

    var body: some View {
        Color.black.aspectRatio(16 / 9, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let running = screen.active && visible && player.isPlaying
                    TimelineView(.animation(minimumInterval: 1 / 24, paused: !running)) { tick in
                        let time = preview ?? player.currentTime
                        let frame = House.Frame(at: time, reduceMotion: reduceMotion)
                        let finished = player.finished && preview == nil
                        let hovered = lastMove.map { !screen.fullScreen || tick.date.timeIntervalSince($0) < 3 } ?? false
                        let show = hovered || focused || voiceOver || preview != nil || adjustingVolume
                            || (!player.isPlaying && !finished)
                        let size = proxy.size
                        let compact = size.width < 480
                        // 窄窗口中字幕需避开标题与进度条；全屏时仍靠近画面下沿。
                        let subtitleY = show ? min(size.height * 0.26, size.height / 2 - (compact ? 106 : 140)) : size.height * 0.30
                        ZStack {
                            HouseArtwork(frame: frame, fullScreen: screen.fullScreen)
                            LinearGradient(colors: [.clear, .black.opacity(0.52)], startPoint: .center, endPoint: .bottom)
                            Color.clear.contentShape(Rectangle()).onTapGesture(count: 2, perform: screen.toggle)
                            HouseSubtitle(time: time, epilogue: epilogue, finished: finished,
                                          scrubbing: preview != nil, fontSize: min(36, max(16, size.width * 0.04)))
                                .offset(y: subtitleY)
                                .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: show)
                            controls(time: time, index: frame.index, width: size.width)
                                .focused($focused)
                                .opacity(show ? 1 : 0.001)
                                .allowsHitTesting(show)
                                .animation(reduceMotion ? nil : .easeInOut(duration: show ? 0.2 : 0.65), value: show)
                        }
                        .frame(width: size.width, height: size.height)
                    }
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active: lastMove = Date()
                case .ended: lastMove = nil
                }
            }
            .onChange(of: player.finished) { if player.finished { lastMove = nil; focused = false } }
            .onGeometryChange(for: Bool.self) { proxy in
                guard let viewport = proxy.bounds(of: .scrollView) else { return true }
                return viewport.intersects(CGRect(origin: .zero, size: proxy.size))
            } action: { visible = $0 }
            .onDisappear { preview = nil; lastMove = nil }
    }

    private func clock(_ time: TimeInterval) -> String {
        let seconds = Int(time)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private func scrubber(time: TimeInterval) -> some View {
        let duration = max(1, player.duration)
        return HStack(spacing: 10) {
            Text(verbatim: clock(time))
            GeometryReader { proxy in
                let width = max(1, proxy.size.width - 8)
                let progress = width * min(1, max(0, time / duration))
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.32)).frame(height: 3)
                    Capsule().fill(LinearGradient(colors: [Self.ice, Self.lilac], startPoint: .leading, endPoint: .trailing))
                        .frame(width: progress + 4, height: 3)
                    Circle().fill(.white).frame(width: 8, height: 8).offset(x: progress)
                }
                .frame(height: 18)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in preview = min(1, max(0, (value.location.x - 4) / width)) * duration }
                    .onEnded { _ in
                        if let preview { player.seek(to: preview) }
                        preview = nil
                    })
            }
            .frame(height: 18)
            .accessibilityRepresentation {
                Slider(value: Binding(get: { time }, set: player.seek), in: 0...duration) {
                    Text(L10n.t("help.radioPosition"))
                }
                .accessibilityValue(clock(time) + " / " + clock(duration))
            }
            Text(verbatim: clock(player.duration.rounded()))
        }
        .disabled(player.duration == 0)
        .font(.system(size: 11).monospacedDigit())
    }

    private func controls(time: TimeInterval, index: Int, width: CGFloat) -> some View {
        let compact = width < 480
        let initial = time == 0 && !player.isPlaying && !player.failed
        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "waveform.circle").foregroundStyle(Self.ice)
                if compact && !initial {
                    Text(verbatim: House.title).lineLimit(1).minimumScaleFactor(0.65)
                } else {
                    Text(verbatim: "BRAINDANCE").tracking(2)
                }
                Spacer(minLength: 0)
                Text(verbatim: String(format: "%02d / %02d", index + 1, House.scenes.count))
                spotify
            }
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 12)
            .background(LinearGradient(colors: [.black.opacity(0.65), .clear], startPoint: .top, endPoint: .bottom))
            Spacer(minLength: 0)
            VStack(spacing: 3) {
                HStack(spacing: 6) {
                    if !compact || initial {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: House.title).font(.system(size: compact ? 13 : 16, weight: .semibold))
                            Text(verbatim: House.artist).font(.caption).foregroundStyle(.white.opacity(0.78))
                        }
                        .lineLimit(1).minimumScaleFactor(0.72)
                        Spacer(minLength: 0)
                    }
                    if !compact || !initial { indicators(index: index) }
                }
                if player.failed { Text(L10n.t("help.radioFailed")).font(.caption) }
                scrubber(time: time)
                HStack(spacing: 4) {
                    HelpSongVolumeSlider(volume: $player.volume, isEditing: $adjustingVolume, compact: compact)
                    Spacer(minLength: 0)
                    screen.button
                }
                .overlay {
                    HStack(spacing: 8) {
                        step(-1, from: index)
                        if !initial { playButton(large: false) }
                        step(1, from: index)
                    }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 10).padding(.top, 12)
            .background(LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .top, endPoint: .bottom))
        }
        .overlay { if initial { playButton(large: true) } }
        .foregroundStyle(.white).buttonStyle(.plain).tint(Self.ice)
    }

    private var spotify: some View {
        Button {
            player.pause()
            openURL(House.spotifyURL)
        } label: {
            Group {
                if let icon = Self.icon {
                    Image(nsImage: icon).renderingMode(.original).resizable().frame(width: 24, height: 24)
                } else {
                    Text(verbatim: "Spotify ↗")
                }
            }
            .opacity(spotifyHover ? 1 : 0.85)
            .scaleEffect(spotifyHover && !reduceMotion ? 1.08 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: spotifyHover)
            .frame(minWidth: 36, minHeight: 36).contentShape(Rectangle())
        }
        .onHover { spotifyHover = $0 }
        .accessibilityLabel("Spotify · " + House.title)
        .accessibilityAddTraits(.isLink).accessibilityRemoveTraits(.isButton)
    }

    private func playButton(large: Bool) -> some View {
        Button(action: player.toggle) {
            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: large ? 22 : 17))
                .frame(width: large ? 54 : 32, height: large ? 54 : 32)
                .background(.black.opacity(large ? 0.38 : 0), in: Circle())
                .overlay(Circle().stroke(.white.opacity(large ? 0.5 : 0)))
                .contentShape(Circle())
        }
        .disabled(player.duration == 0)
        .accessibilityLabel(L10n.t(player.isPlaying ? "help.radioPause" : "help.radioPlay") + " · " + House.title)
    }

    private func step(_ direction: Int, from index: Int) -> some View {
        let target = index + direction
        return Button { player.seek(to: House.scenes[target].start) } label: {
            Image(systemName: direction < 0 ? "backward.end.fill" : "forward.end.fill")
                .frame(width: 26, height: 28).contentShape(Rectangle())
        }
        .disabled(!House.scenes.indices.contains(target) || player.duration == 0)
        .accessibilityLabel(L10n.t(direction < 0 ? "help.previousImage" : "help.nextImage"))
    }

    private func indicators(index: Int) -> some View {
        HStack(spacing: 0) {
            ForEach(House.scenes.indices, id: \.self) { i in
                Button { player.seek(to: House.scenes[i].start) } label: {
                    Circle().fill(index == i ? Self.ice : .white.opacity(0.48))
                        .frame(width: 6, height: 6)
                        .frame(width: 16, height: 24).contentShape(Rectangle())
                }
                .accessibilityLabel(clock(House.scenes[i].start))
                .accessibilityAddTraits(index == i ? .isSelected : [])
            }
        }
        .disabled(player.duration == 0)
    }
}
