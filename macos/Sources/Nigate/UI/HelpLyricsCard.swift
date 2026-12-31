import AppKit
import SwiftUI

struct HelpSongVolumeSlider: View {
    @Binding var volume: Float
    @Binding var isEditing: Bool
    var compact = false

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: volume == 0 ? "speaker.slash.fill" : "speaker.wave.3.fill", variableValue: Double(volume))
                .frame(width: 16)
                .accessibilityHidden(true)
            Slider(value: $volume, in: 0...1, onEditingChanged: { isEditing = $0 }) {
                Text(L10n.t("help.radioVolume"))
            }
            .labelsHidden().controlSize(.mini)
            .frame(minWidth: 44, maxWidth: compact ? 44 : 72)
            .accessibilityValue(Text(volume, format: .percent.precision(.fractionLength(0))))
        }
        .onDisappear { isEditing = false }
    }
}

struct HelpLyricsCard: View {
    let player: HelpRadioPlayer
    @AppStorage("help.rustyDreamHeartbeatEnabled") private var heartbeatEnabled = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let prepareHeartbeat = heartbeatEnabled && !reduceMotion
        HelpSongCinema(player: player, controlsInset: 36) { screen in
            RustyDreamPlayer(player: player, screen: screen, heartbeatEnabled: $heartbeatEnabled)
                .frame(height: screen.fullScreen ? nil : 360)
        }
        .task(id: prepareHeartbeat) {
            if prepareHeartbeat { await player.prepare() }
        }
    }
}

private struct RustyDreamPlayer: View {
    @Bindable var player: HelpRadioPlayer
    let screen: HelpSongScreen
    @Binding var heartbeatEnabled: Bool
    @State private var hoveringHeartbeat = false
    @State private var adjustingVolume = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.openURL) private var openURL
    @State private var preview: TimeInterval?
    @State private var lastMove: Date?
    @State private var visible = false
    @FocusState private var focused: Bool

    private static let portrait = HelpImageLayout.url(for: HelpLyrics.portrait).flatMap { NSImage(contentsOf: $0) }
    private static let spotifyIcon = L10n.resource("Icons/spotify.svg").flatMap { NSImage(contentsOf: $0) }
    private static let blood = Color(nsColor: HelpShatterFrame.blood)
    private static let glow = Color(nsColor: HelpShatterFrame.crimson).opacity(0.42)
    private static let warmWhite = Color(red: 1, green: 0.98, blue: 0.94)
    private static let translationColor = Color(red: 1, green: 176 / 255, blue: 160 / 255)
    private let lyrics = HelpLyrics.song
    private var showsHeartbeat: Bool { heartbeatEnabled && !reduceMotion }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let scale = screen.fullScreen ? max(1, min(2.4, size.width / 540, size.height / 410)) : 1
            let running = screen.active && visible && player.isPlaying && preview == nil
            TimelineView(.animation(minimumInterval: showsHeartbeat ? 1 / 30 : 0.08, paused: !running)) { tick in
                let time = preview ?? player.currentTime
                let hovered = lastMove.map { !screen.fullScreen || tick.date.timeIntervalSince($0) < 3 } ?? false
                stage(time: time, scale: scale, compact: size.width < 440, hovered: hovered)
            }
            .frame(width: size.width, height: size.height)
            .background { artwork }
            .clipped()
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active: lastMove = Date()
            case .ended: lastMove = nil
            }
        }
        .onAppear { if screen.fullScreen { lastMove = Date() } }
        .onGeometryChange(for: Bool.self) { proxy in
            guard let viewport = proxy.bounds(of: .scrollView) else { return true }
            return viewport.intersects(CGRect(origin: .zero, size: proxy.size))
        } action: { visible = $0 }
        .onDisappear { preview = nil; lastMove = nil }
    }

    private func stage(time: TimeInterval, scale: CGFloat, compact: Bool, hovered: Bool) -> some View {
        let outro = lyrics.inOutro(at: time)
        let showControls = (!screen.fullScreen && !outro) || !player.isPlaying || hovered
            || focused || voiceOver || preview != nil || adjustingVolume
        let inset: CGFloat = compact ? 12 : 20 * scale
        return ZStack {
            if let index = lyrics.index(at: time), !outro {
                lyricWindow(at: index, time: time, scale: scale)
                    .offset(y: -9 * scale)
                    .transition(.opacity)
            }
            if showsHeartbeat, screen.active, visible, !outro, time > 0, let waveform = player.waveform {
                HelpHeartbeat(waveform: waveform, time: time, color: Self.blood)
                    .frame(maxWidth: 560 * scale).frame(height: 30 * scale)
                    .padding(.horizontal, inset + 6)
                    .padding(.bottom, 54 * scale)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .opacity(player.isPlaying || preview != nil ? 1 : 0.58)
                    .transition(.opacity)
            }
            Color.clear.contentShape(Rectangle()).onTapGesture(count: 2, perform: screen.toggle)
            VStack(spacing: 0) {
                header(scale: min(scale, 1.5))
                Spacer(minLength: 0)
                if player.failed { Text(L10n.t("help.radioFailed")).font(.caption) }
                controls(time: time, compact: compact)
            }
            .padding(.horizontal, inset)
            .padding(.vertical, 20 * scale)
            .opacity(showControls ? 1 : 0.001)
            .allowsHitTesting(showControls)
            .animation(reduceMotion ? nil : .easeInOut(duration: showControls ? 0.25 : 1.4), value: showControls)
        }
        .foregroundStyle(.white)
        .background {
            // 尾奏先露出原画，再逐渐压暗；悬停或暂停随时可以找回控件。
            let dimmed = outro && time >= player.duration - 5
            Color.black.opacity(dimmed ? 0.48 : 0)
                .animation(reduceMotion ? nil : .easeInOut(duration: dimmed ? 3 : 0.6), value: dimmed)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.9), value: outro)
    }

    private func header(scale: CGFloat) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: HelpLyrics.title)
                    .font(.system(size: 19 * scale, weight: .semibold, design: .rounded))
                    .foregroundStyle(Self.blood)
                    .shadow(color: .black.opacity(0.8), radius: 3, y: 1)
                if let track = player.currentTrack {
                    Text(verbatim: track.artist + " · " + track.album.uppercased())
                        .font(.system(size: 10 * scale, weight: .medium)).tracking(1.1)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1).minimumScaleFactor(0.75)
                }
            }
            Spacer()
            Button {
                openURL(HelpLyrics.spotifyURL)
            } label: {
                HStack(spacing: 5) {
                    if let icon = Self.spotifyIcon {
                        Image(nsImage: icon).resizable().frame(width: 16, height: 16)
                    }
                    Text(verbatim: "Spotify")
                    Image(systemName: "arrow.up.right").font(.caption2)
                }
                .font(.system(size: 12, weight: .medium))
                .padding(.vertical, 4).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Spotify · " + HelpLyrics.title)
            .accessibilityAddTraits(.isLink)
            .accessibilityRemoveTraits(.isButton)
        }
    }

    private var artwork: some View {
        ZStack {
            Color.black
            if let portrait = Self.portrait {
                Image(nsImage: portrait).resizable().scaledToFill().blur(radius: 28)
                Image(nsImage: portrait).resizable().scaledToFit()
                    .mask(LinearGradient(colors: [.clear, .black, .black, .black, .black, .black, .clear],
                                         startPoint: .leading, endPoint: .trailing))
            }
            LinearGradient(colors: [.black.opacity(0.74), .black.opacity(0.36), .black.opacity(0.72)],
                           startPoint: .top, endPoint: .bottom)
        }
        .accessibilityHidden(true)
    }

    private func lyricWindow(at index: Int, time: TimeInterval, scale: CGFloat) -> some View {
        let current = lyrics.lines[index]
        let accent = current.text == "请别定义我"
        // 先让歌词滚到中央，再跟随播放头展开、提亮。减少动态效果时直接显示高亮。
        let progress = reduceMotion ? 1 : min(1, max(0, (time - current.start - 0.42) / 0.8))
        let emphasis = accent ? CGFloat(progress * progress * (3 - 2 * progress)) : 0
        let activeColor = emphasis == 0 ? Self.blood : Color(nsColor: HelpShatterFrame.blood
            .blended(withFraction: emphasis, of: HelpShatterFrame.rim) ?? HelpShatterFrame.blood)
        let range = max(0, index - 2)..<min(lyrics.lines.count, index + 3)
        return ZStack {
            ForEach(range, id: \.self) { i in
                let line = lyrics.lines[i]
                let distance = abs(i - index)
                let active = distance == 0
                let opacity = distance == 1 ? 0.45 : 0.2
                if active || (!line.solo && !current.solo) {
                    VStack(spacing: 3 * scale) {
                        Text(verbatim: line.text)
                            .font(.system(size: 25 * scale, weight: active ? .semibold : .medium))
                            .tracking(line.solo ? 3 : active ? 2 * emphasis : 0)
                            .foregroundStyle(active ? activeColor : Self.warmWhite)
                            .shadow(color: active ? Self.glow : .clear, radius: 5)
                        if active, let translation = line.translation {
                            Text(verbatim: translation)
                                .font(.system(size: 14 * scale, weight: .medium))
                                .foregroundStyle(Self.translationColor)
                        }
                    }
                    .lineLimit(1).minimumScaleFactor(0.55)
                    .shadow(color: .black.opacity(0.85), radius: 3, y: 1)
                    .scaleEffect(active ? 1 + 0.08 * emphasis : distance == 1 ? 0.74 : 0.64)
                    .opacity(active ? 1 : accent ? opacity * 0.45 : opacity)
                    .offset(y: CGFloat(i - index) * 44 * scale)
                    .transition(.opacity)
                    .accessibilityElement(children: .combine)
                    .accessibilityHidden(distance != 0)
                }
            }
        }
        .padding(.horizontal, 16 * scale)
        .frame(maxWidth: .infinity).frame(height: 220 * scale)
        .background {
            LinearGradient(colors: [.clear, .black.opacity(0.38), .clear], startPoint: .top, endPoint: .bottom)
        }
        .mask(LinearGradient(stops: [
            .init(color: .clear, location: 0), .init(color: .black, location: 0.14),
            .init(color: .black, location: 0.86), .init(color: .clear, location: 1)
        ], startPoint: .top, endPoint: .bottom))
        .animation(reduceMotion || preview != nil ? nil : .easeInOut(duration: 0.42), value: index)
    }

    private func controls(time: TimeInterval, compact: Bool) -> some View {
        HStack(spacing: compact ? 5 : 10) {
            Button(action: player.toggle) {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 18)).frame(width: 32, height: 32)
                    .foregroundStyle(Self.blood)
                    .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t(player.isPlaying ? "help.radioPause" : "help.radioPlay") + " · " + HelpLyrics.title)
            Text(verbatim: clock(time))
            Slider(value: Binding(get: { time }, set: { value in
                if preview != nil { preview = value } else { player.seek(to: value) }
            }), in: 0...max(1, player.duration), onEditingChanged: { dragging in
                if dragging {
                    preview = player.currentTime
                } else if let target = preview {
                    player.seek(to: target)
                    preview = nil
                }
            }) { Text(L10n.t("help.radioPosition")) }
            .labelsHidden().controlSize(.small).tint(Self.blood)
            .accessibilityValue(clock(time) + " / " + clock(player.duration))
            Text(verbatim: clock(player.duration.rounded()))
            HelpSongVolumeSlider(volume: $player.volume, isEditing: $adjustingVolume, compact: compact)
                .tint(Self.blood)
            heartbeatButton
            screen.button.font(.system(size: screen.fullScreen ? 16 : 13, weight: .medium))
        }
        .font(.system(size: screen.fullScreen ? 14 : 11).monospacedDigit())
        .focused($focused)
        .disabled(player.duration == 0)
    }

    private var heartbeatButton: some View {
        Button { heartbeatEnabled.toggle() } label: {
            Image(systemName: showsHeartbeat ? "waveform" : "waveform.slash")
                .font(.system(size: screen.fullScreen ? 18 : 15, weight: .medium))
                .foregroundStyle(showsHeartbeat ? Self.blood : Color.white.opacity(0.75))
                .frame(width: 30, height: 30)
                .background(.white.opacity(hoveringHeartbeat ? 0.15 : 0), in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hoveringHeartbeat = $0 }
        .accessibilityRepresentation {
            Toggle(L10n.t("help.heartbeatVisualization"), isOn: reduceMotion ? .constant(false) : $heartbeatEnabled)
                .accessibilityIdentifier("help.rustyDreamHeartbeatToggle")
        }
        .disabled(reduceMotion)
    }

    private func clock(_ time: TimeInterval) -> String {
        let seconds = Int(time)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
