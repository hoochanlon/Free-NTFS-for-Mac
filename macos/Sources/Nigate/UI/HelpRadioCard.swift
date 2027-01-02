import AVFoundation
import SwiftUI

struct HelpCutCornerPanel: Shape {
    let cut: CGFloat

    func path(in rect: CGRect) -> Path {
        let inset = min(cut, rect.width / 2, rect.height / 2)
        var path = Path()
        path.addLines([
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX - inset, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY + inset),
            CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: rect.minX + inset, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY - inset)
        ])
        path.closeSubpath()
        return path
    }
}

/// 插播只改变信号栏内部的绘制范围，不参与电台正文的排版和搜索。
struct HelpRadioBroadcast {
    // 各语言手册接收同一段中文广播。
    static let message = "富强、民主、文明、和谐、自由、平等、公正、法治、爱国、敬业、诚信、友善。"
        + "高举历届理论共同编织的伟大旗帜，全面贯彻已经证明正确、也将继续证明正确的重要思想，"
        + "继往开来，与时俱进，举一反三，在既定道路上不断开创新局面，全面建设小康社会，"
        + "加快推进社会主义现代化，为开创这项伟大事业的新局面而奋斗。"

    struct Frame {
        let waveWidth: CGFloat
        var interference: CGFloat = 0
        var messageX: CGFloat?
    }

    static let gap: CGFloat = 12
    private static let speed: CGFloat = 40
    private static let transition = 0.35
    private static let shifts: [CGFloat] = [4, -7, 3, -5, 2]

    private var played: TimeInterval = 0
    private var started: Date?

    mutating func setPlaying(_ playing: Bool, at date: Date) {
        guard playing != (started != nil) else { return }
        if let started { played += max(0, date.timeIntervalSince(started)) }
        started = playing ? date : nil
    }

    func frame(at date: Date, width: CGFloat, messageWidth: CGFloat, playingMusic: Bool = false) -> Frame {
        let elapsed = played + (started.map { max(0, date.timeIntervalSince($0)) } ?? 0)
        // 长插播期间也给真实波形留出足够的显示空间。
        let compact = playingMusic ? width * 0.46 : min(56, width / 5)
        let viewport = max(0, width - compact - Self.gap)
        // 字幕从右缘入场，末字完全离开左缘才允许波形展开。
        let scroll = (viewport + messageWidth) / Self.speed
        let interferenceStart = 3.0
        let shiftDuration = 0.05
        let shrinkStart = interferenceStart + shiftDuration * Double(Self.shifts.count)
        let scrollStart = shrinkStart + Self.transition
        let expandStart = scrollStart + scroll
        let time = elapsed.truncatingRemainder(dividingBy: expandStart + Self.transition)

        if time < interferenceStart { return Frame(waveWidth: width) }
        if time < shrinkStart {
            let index = Int((time - interferenceStart) / shiftDuration)
            return Frame(waveWidth: width, interference: Self.shifts[index])
        }
        if time >= scrollStart && time < expandStart {
            let x = viewport - (time - scrollStart) * Self.speed
            return Frame(waveWidth: compact, messageX: x)
        }
        // 收缩与恢复共用一条缓入缓出曲线，左端的波形始终连续。
        let remaining = time < scrollStart ? scrollStart - time : time - expandStart
        let t = remaining / Self.transition
        return Frame(waveWidth: compact + (width - compact) * t * t * (3 - 2 * t))
    }
}

struct HelpRadioCard: View {
    let transcript: HelpMarkdownText
    @Environment(HelpRadioPlayer.self) private var radio: HelpRadioPlayer?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("help.radioVideoEnabled") private var videoEnabled = true

    private static var videoURL: URL? { L10n.resource("Help/cyberpunk2027/videos/Night City.mp4") }
    private let cyan = Color(red: 0.22, green: 0.93, blue: 0.98)
    private let panel = HelpCutCornerPanel(cut: 16)

    var body: some View {
        // 系统限制动效时不自动播放，也不覆盖用户保存的开关状态。
        let availableVideo = reduceMotion ? nil : Self.videoURL
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 12) {
                BroadcastSignal(cyan: cyan, radio: radio)
                if availableVideo != nil {
                    VideoSwitch(isOn: $videoEnabled, cyan: cyan)
                        .fixedSize()
                }
            }

            if let radio, let track = radio.currentTrack {
                HelpRadioControls(player: radio, track: track, cyan: cyan)
                    .task(id: track.url) { await radio.prepare() }
            }

            transcript.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 20)
        .padding(.top, 15)
        .padding(.bottom, 19)
        .background {
            LinearGradient(
                colors: [Color(red: 0.04, green: 0.12, blue: 0.17), Color(red: 0.05, green: 0.04, blue: 0.10)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .overlay {
                if videoEnabled, let url = availableVideo {
                    NightCityBackground(url: url).opacity(0.35)
                }
            }
            .clipShape(panel)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .overlay {
            panel.stroke(cyan.opacity(0.6), lineWidth: 1).allowsHitTesting(false)
        }
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 4) {
                ForEach(0..<3) { _ in
                    Rectangle().frame(width: 5, height: 3)
                }
                Rectangle().frame(width: 44, height: 3)
            }
            .foregroundStyle(HelpCalloutKind.radio.tint)
            .padding(.trailing, 20)
            .accessibilityHidden(true)
        }
        .environment(\.colorScheme, .dark)
    }

    // 以整张卡片判断可见性：信号栏滚出视口后，广播词后面的夜景仍应播放。
    private struct NightCityBackground: View {
        let url: URL
        @Environment(\.controlActiveState) private var activeState
        @State private var isVisible = false
        @State private var movie: AVURLAsset?

        var body: some View {
            let shouldPlay = isVisible && activeState != .inactive
            Color.clear
                .overlay {
                    if let movie {
                        LoopingVideoBackground(asset: movie, shouldPlay: shouldPlay)
                    }
                }
                .onGeometryChange(for: Bool.self) { proxy in
                    guard let viewport = proxy.bounds(of: .scrollView) else { return true }
                    return viewport.intersects(CGRect(origin: .zero, size: proxy.size))
                } action: { isVisible = $0 }
                .task(id: shouldPlay) {
                    guard shouldPlay, movie == nil,
                          let asset = await LoopingVideoBackground.loadAsset(at: url), !Task.isCancelled else { return }
                    movie = asset
                }
        }
    }

    private struct VideoSwitch: View {
        @Binding var isOn: Bool
        let cyan: Color
        @State private var hovering = false

        var body: some View {
            let title = L10n.t("help.radioVideoBackground")
            let tint = isOn ? cyan : Color.white.opacity(0.75)
            let shape = HelpCutCornerPanel(cut: 5)
            Button {
                isOn.toggle()
            } label: {
                HStack(spacing: 0) {
                    Text(verbatim: title)
                        .foregroundStyle(tint)
                        .padding(.horizontal, 8)
                    // 状态位等宽，切换时不改变旁边波形和字幕的可用宽度。
                    Text(verbatim: isOn ? "ON" : "OFF")
                        .foregroundStyle(isOn ? Color.black : tint)
                        .frame(width: 30, height: 24)
                        .background(isOn ? cyan : Color.white.opacity(0.12))
                }
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(0.5)
                .background(Color.black.opacity(0.55))
                .background(hovering ? cyan.opacity(0.45) : Color.clear)
                .clipShape(shape)
                .overlay(shape.stroke(hovering ? cyan : tint.opacity(0.75), lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .accessibilityRepresentation {
                Toggle(title, isOn: $isOn)
                    .accessibilityIdentifier("help.radioVideoToggle")
            }
        }
    }

    private struct BroadcastSignal: View {
        let cyan: Color
        let radio: HelpRadioPlayer?
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.controlActiveState) private var activeState
        @State private var isVisible = false
        @State private var broadcast = HelpRadioBroadcast()
        @State private var messageWidth: CGFloat = 0
        @State private var hovering = false
        @State private var showingMessage = false

        private static let amber = Color(red: 1, green: 0.72, blue: 0.30)
        private static let levels: [CGFloat] = [2, 4, 3, 7, 12, 5, 9, 4, 2, 3, 6, 3, 5, 9, 14, 20, 12, 6, 10, 5, 2, 4, 2]

        var body: some View {
            let animate = isVisible && !reduceMotion && activeState != .inactive
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animate)) { timeline in
                let time = animate ? timeline.date.timeIntervalSince1970 : 0
                let period = 1.6
                let phase = time.truncatingRemainder(dividingBy: period) / period
                HStack(spacing: 12) {
                    stationBadge(phase: phase, animate: animate)
                        .accessibilityHidden(true)
                    Group {
                        if reduceMotion {
                            staticMessage
                        } else {
                            signal(at: timeline.date, offset: CGFloat(time * 14), animate: animate)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(Text(verbatim: HelpRadioBroadcast.message))
                        }
                    }
                    .frame(height: 22)
                    onAir(phase: phase)
                        .accessibilityHidden(true)
                }
            }
            .onGeometryChange(for: Bool.self) { proxy in
                guard let viewport = proxy.bounds(of: .scrollView) else { return true }
                return viewport.intersects(CGRect(origin: .zero, size: proxy.size))
            } action: { isVisible = $0 }
            // 悬停只冻结插播时间，波形、台标和直播灯继续工作。
            .onChange(of: animate && !hovering, initial: true) { _, playing in
                broadcast.setPlaying(playing, at: .now)
            }
            .onDisappear {
                broadcast.setPlaying(false, at: .now)
                hovering = false
            }
        }

        private var staticMessage: some View {
            Button {
                showingMessage = true
            } label: {
                HStack(spacing: 5) {
                    Text(verbatim: HelpRadioBroadcast.message)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Self.amber)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showingMessage) {
                Text(verbatim: HelpRadioBroadcast.message)
                    .lineSpacing(5)
                    .frame(width: 340)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding()
                    .modifier(ContentTextSelection())
            }
        }

        private func signal(at date: Date, offset: CGFloat, animate: Bool) -> some View {
            GeometryReader { proxy in
                let width = proxy.size.width
                let playing = radio?.isPlaying == true
                let frame = broadcast.frame(at: date, width: width, messageWidth: messageWidth, playingMusic: playing)
                waveform(offset: offset, animate: animate, interference: frame.interference,
                         music: playing ? radio?.waveform : nil, time: playing ? radio?.currentTime : nil)
                    .frame(width: frame.waveWidth)
                if let x = frame.messageX {
                    let start = frame.waveWidth + HelpRadioBroadcast.gap
                    marquee(x: x, width: max(0, width - start))
                        .contentShape(Rectangle())
                        .onContinuousHover { phase in
                            // 只命中已滚入的文字，避免指针停在空白处挡住开场。
                            if case let .active(point) = phase {
                                hovering = (x..<(x + messageWidth)).contains(point.x)
                            } else {
                                hovering = false
                            }
                        }
                        .onDisappear { hovering = false }
                        .offset(x: start)
                }
            }
            .clipped()
        }

        private func marquee(x: CGFloat, width: CGFloat) -> some View {
            let fade = min(12, width / 2)
            return Text(verbatim: HelpRadioBroadcast.message)
                .font(.system(size: 13, weight: .medium))
                .tracking(0.9)
                .foregroundStyle(Self.amber)
                .fixedSize()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { messageWidth = $0 }
                .offset(x: x)
                .frame(width: width, height: 22, alignment: .leading)
                .mask {
                    HStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .white], startPoint: .leading, endPoint: .trailing)
                            .frame(width: fade)
                        Rectangle()
                        LinearGradient(colors: [.white, .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: fade)
                    }
                }
        }

        private func stationBadge(phase: Double, animate: Bool) -> some View {
            // 与红点共用周期：天线常亮，内外两层信号弧依次点亮，暂停时显示完整图标。
            let strength = animate ? (phase < 0.2 ? 0.0 : phase < 0.45 ? 0.4 : 1.0) : 1.0
            return HStack(spacing: 7) {
                Image(systemName: HelpCalloutKind.radio.symbol, variableValue: strength)
                    .animation(animate ? .easeInOut(duration: 0.15) : nil, value: strength)
                Text(verbatim: "NIGATE FM").tracking(1.3)
            }
            .font(.system(size: 13, weight: .black, design: .monospaced))
            .foregroundStyle(.black)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(HelpCalloutKind.radio.tint, in: HelpCutCornerPanel(cut: 6))
            .fixedSize()
        }

        private func onAir(phase: Double) -> some View {
            // 红点最亮时发出一圈波纹；暂停时相位为零，保持原来的常亮状态。
            let pulse = (1 + cos(phase * 2 * .pi)) / 2
            let ripple = sqrt(phase)
            let diameter = CGFloat(7 + 10 * ripple)
            return HStack(spacing: 6) {
                Circle()
                    .frame(width: 7, height: 7)
                    .opacity(0.3 + 0.7 * pulse)
                    .background {
                        Circle()
                            .stroke(lineWidth: 1)
                            .frame(width: diameter, height: diameter)
                            .opacity(0.7 * sin(ripple * .pi))
                    }
                Text(verbatim: "ON AIR").tracking(1)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .opacity(0.85 + 0.15 * pulse)
            }
            .foregroundStyle(Color(red: 1, green: 0.36, blue: 0.42))
            .fixedSize()
        }

        private func waveform(offset: CGFloat, animate: Bool, interference: CGFloat,
                              music: HelpRadioWaveform?, time: TimeInterval?) -> some View {
            let levels = Self.levels
            return Canvas { context, size in
                var bars = Path()
                let count = Int(size.width / 4)
                for index in 0..<count {
                    let x = CGFloat(index) * 4
                    if let time {
                        // 分析未就绪时只画基线，不用待机动画冒充音乐信号。
                        // 最新采样在右端；以零电平为中轴，保留波峰与波谷的不对称性。
                        let peak = music?.peak(at: time, barsBack: count - index - 1) ?? .init()
                        let half = size.height / 2
                        let top = half * (1 - min(1, CGFloat(peak.high)))
                        let bottom = half * (1 - max(-1, CGFloat(peak.low)))
                        bars.addRect(CGRect(x: x, y: top, width: 2, height: max(1, bottom - top)))
                        continue
                    }
                    // 待机时固定柱子的位置，插值采样让波峰向左流动。
                    let position = CGFloat(index) + offset
                    let sample = Int(position) % levels.count
                    let next = levels[(sample + 1) % levels.count]
                    let level = levels[sample] + (next - levels[sample]) * (position - floor(position))
                    let gain = animate ? 0.8 + 0.3 * sin(position * 0.17) : 1
                    let height = max(2, level * gain)
                    bars.addRect(CGRect(x: CGFloat(index) * 4, y: (size.height - height) / 2, width: 2, height: height))
                }
                context.fill(bars, with: .color(cyan))
                if interference != 0 {
                    // 只错开中间一条扫描带，台标和直播灯不受干扰。
                    let band = CGRect(x: 0, y: size.height / 2 - 3, width: size.width, height: 6)
                    context.clip(to: Path(band))
                    context.translateBy(x: interference, y: 1)
                    context.fill(bars, with: .color(Self.amber.opacity(0.85)))
                }
            }
        }
    }
}

extension HelpCalloutKind {
    var symbol: String {
        switch self {
        case .radio: "antenna.radiowaves.left.and.right"
        case .tip: "lightbulb"
        case .important: "exclamationmark.circle"
        case .warning, .caution: "exclamationmark.triangle"
        case .note: "info.circle"
        }
    }

    var tint: Color {
        switch self {
        case .radio: Color(red: 0.98, green: 0.97, blue: 0.10)
        case .tip: .green
        case .important: .orange
        case .warning, .caution: .red
        case .note: .accentColor
        }
    }
}
