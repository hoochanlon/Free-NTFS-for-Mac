import SwiftUI

struct HelpRadioControls: View {
    @Bindable var player: HelpRadioPlayer
    let track: HelpRadioTrack
    let cyan: Color
    private let yellow = HelpCalloutKind.radio.tint
    @State private var preview: TimeInterval?

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 12) {
                playbackButtons
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: track.title)
                        .font(.system(size: 15, weight: .bold))
                    Text(verbatim: track.artist)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(cyan)
                    Text(verbatim: track.album)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.7))
                }
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                Spacer(minLength: 0)
                ViewThatFits(in: .horizontal) {
                    Text(verbatim: player.isPlaying ? "NOW PLAYING" : "OST")
                        .tracking(1)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .overlay(HelpCutCornerPanel(cut: 5).stroke(lineWidth: 1))
                        .fixedSize()
                    Image(systemName: "music.note")
                }
                .foregroundStyle(yellow)
                .accessibilityHidden(true)
            }
            if player.failed {
                Text(L10n.t("help.radioFailed")).font(.caption).foregroundStyle(.orange)
            }
            TimelineView(.animation(minimumInterval: 0.2, paused: !player.isPlaying || !player.controlsVisible)) { _ in
                let time = preview ?? player.currentTime
                HStack(spacing: 9) {
                    Text(verbatim: clock(time))
                    scrubber(time: time)
                    Text(verbatim: clock(player.duration))
                    RadioVolumeKnob(volume: $player.volume, cyan: cyan)
                }
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.85))
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 9)
        .overlay(alignment: .top) { cyan.opacity(0.24).frame(height: 1) }
        .overlay(alignment: .bottom) { cyan.opacity(0.24).frame(height: 1) }
        .onGeometryChange(for: Bool.self) { proxy in
            guard let viewport = proxy.bounds(of: .scrollView) else { return true }
            return viewport.contains(CGPoint(x: 20, y: proxy.size.height / 2))
        } action: { player.controlsVisible = $0 }
        .onChange(of: track.url) { preview = nil }
        .onDisappear {
            player.controlsVisible = false
            preview = nil
        }
    }

    private var playbackButtons: some View {
        let canSwitch = HelpRadioPlayer.tracks.count > 1
        return HStack(spacing: 6) {
            if canSwitch {
                trackButton("backward.end.fill", label: "help.radioPrevious", action: player.previousTrack)
            }
            Button(action: player.toggle) {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 40, height: 40)
                    .background(yellow, in: HelpCutCornerPanel(cut: 8))
            }
            .disabled(player.duration == 0)
            .accessibilityLabel(L10n.t(player.isPlaying ? "help.radioPause" : "help.radioPlay")
                                + " · " + track.title)
            if canSwitch {
                trackButton("forward.end.fill", label: "help.radioNext", action: player.nextTrack)
            }
        }
        .fixedSize()
    }

    private func trackButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        let shape = HelpCutCornerPanel(cut: 6)
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(cyan)
                .frame(width: 30, height: 30)
                .background(cyan.opacity(0.1), in: shape)
                .overlay(shape.stroke(cyan.opacity(0.7), lineWidth: 1))
                .contentShape(Rectangle())
        }
        .accessibilityLabel(L10n.t(label))
    }

    private func scrubber(time: TimeInterval) -> some View {
        let duration = max(1, player.duration)
        return GeometryReader { proxy in
            let width = max(1, proxy.size.width - 8)
            let progress = width * min(1, max(0, time / duration))
            ZStack(alignment: .leading) {
                Rectangle().fill(.white.opacity(0.22)).frame(height: 2)
                Rectangle().fill(cyan).frame(width: progress + 4, height: 2)
                Rectangle().fill(yellow).frame(width: 8, height: 10).offset(x: progress)
            }
            .frame(height: 22)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    preview = min(1, max(0, (value.location.x - 4) / width)) * duration
                }
                .onEnded { _ in
                    if let preview { player.seek(to: preview) }
                    preview = nil
                })
        }
        .frame(height: 22)
        .accessibilityRepresentation {
            Slider(value: Binding(get: { time }, set: player.seek), in: 0...duration) {
                Text(L10n.t("help.radioPosition"))
            }
            .accessibilityValue(clock(time) + " / " + clock(duration))
        }
        .disabled(player.duration == 0)
    }

    private func clock(_ time: TimeInterval) -> String {
        let seconds = Int(time)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

private struct RadioVolumeKnob: View {
    @Binding var volume: Float
    let cyan: Color
    private let yellow = HelpCalloutKind.radio.tint
    @State private var hovering = false
    @State private var drag: RadioVolumeDrag?
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 4) {
            ZStack {
                Circle().fill(.black.opacity(0.65))
                    .overlay(Circle().strokeBorder(cyan.opacity(hovering || focused ? 0.8 : 0.28)))
                    .frame(width: 28, height: 28)
                arc(1, color: .white.opacity(0.22))
                arc(CGFloat(volume), color: cyan)
                Capsule().fill(yellow)
                    .frame(width: 2.5, height: 7)
                    .offset(y: -13)
                    .rotationEffect(.degrees((Double(volume) - 0.5) * 270))
                Image(systemName: volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 10, weight: .medium))
            }
            .frame(width: RadioVolumeDrag.diameter, height: RadioVolumeDrag.diameter)
            .contentShape(Circle())
            .onHover { hovering = $0 }
            .gesture(turn)
            .focusable()
            .focused($focused)
            .onMoveCommand { direction in
                switch direction {
                case .up, .right: volume = min(1, volume + 0.01)
                case .down, .left: volume = max(0, volume - 0.01)
                default: break
                }
            }
            Text(volume, format: .percent.precision(.fractionLength(0)))
                .foregroundStyle(drag == nil ? cyan : yellow)
                .frame(width: 34, alignment: .trailing)
        }
        .fixedSize()
        .accessibilityRepresentation {
            Slider(value: $volume, in: 0...1, step: 0.01) { Text(L10n.t("help.radioVolume")) }
        }
    }

    private func arc(_ fraction: CGFloat, color: Color) -> some View {
        Circle().trim(from: 0, to: 0.75 * fraction)
            .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .rotationEffect(.degrees(135))
            .frame(width: 34, height: 34)
    }

    private var turn: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { event in
                if drag == nil {
                    focused = true
                    drag = RadioVolumeDrag(start: event.startLocation, volume: volume)
                }
                if let level = drag?.value(at: event.location) { volume = level }
            }
            .onEnded { _ in drag = nil }
    }
}

/// 外圈按顺时针方向覆盖 270°；从中心或底部缺口起拖时，按垂直位移微调。
struct RadioVolumeDrag {
    static let diameter: CGFloat = 40
    private static let sweep: CGFloat = 1.5 * .pi
    private let startY: CGFloat
    private let initial: Float
    private var lastAngle: CGFloat?

    init(start: CGPoint, volume: Float) {
        startY = start.y
        initial = volume
        if let angle = Self.angle(at: start), abs(angle) <= Self.sweep / 2 {
            lastAngle = angle
        }
    }

    private static func angle(at point: CGPoint) -> CGFloat? {
        let x = point.x - diameter / 2
        let y = diameter / 2 - point.y
        guard hypot(x, y) >= 11 else { return nil }
        return atan2(x, y)
    }

    mutating func value(at point: CGPoint) -> Float {
        guard let lastAngle else {
            return min(1, max(0, initial + Float(startY - point.y) / 160))
        }
        // 不跨越底部缺口跳到另一端，避免静音突然变成满音量。
        if let angle = Self.angle(at: point), abs(angle - lastAngle) < .pi {
            self.lastAngle = angle
        }
        return min(1, max(0, Float(0.5 + (self.lastAngle ?? lastAngle) / Self.sweep)))
    }
}
