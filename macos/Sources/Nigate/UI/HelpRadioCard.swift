import SwiftUI

struct HelpRadioCard: View {
    let transcript: HelpMarkdownText

    private let cyan = Color(red: 0.22, green: 0.93, blue: 0.98)
    private let panel = Panel(cut: 16)

    private struct Panel: Shape {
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

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            BroadcastSignal(cyan: cyan)
                .accessibilityHidden(true)

            transcript.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 20)
        .padding(.top, 15)
        .padding(.bottom, 19)
        .background(LinearGradient(
            colors: [Color(red: 0.04, green: 0.12, blue: 0.17), Color(red: 0.05, green: 0.04, blue: 0.10)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        ), in: panel)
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

    private struct BroadcastSignal: View {
        let cyan: Color
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.controlActiveState) private var activeState
        @State private var isVisible = false

        private static let levels: [CGFloat] = [2, 4, 3, 7, 12, 5, 9, 4, 2, 3, 6, 3, 5, 9, 14, 20, 12, 6, 10, 5, 2, 4, 2]

        var body: some View {
            let animate = isVisible && !reduceMotion && activeState != .inactive
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animate)) { timeline in
                let time = animate ? timeline.date.timeIntervalSince1970 : 0
                let period = 1.6
                let phase = time.truncatingRemainder(dividingBy: period) / period
                HStack(spacing: 12) {
                    stationBadge(phase: phase, animate: animate)
                    waveform(offset: CGFloat(time * 14), animate: animate)
                        .frame(height: 22)
                    onAir(phase: phase)
                }
            }
            .onGeometryChange(for: Bool.self) { proxy in
                guard let viewport = proxy.bounds(of: .scrollView) else { return true }
                return viewport.intersects(CGRect(origin: .zero, size: proxy.size))
            } action: { isVisible = $0 }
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
            .background(HelpCalloutKind.radio.tint, in: Panel(cut: 6))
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

        private func waveform(offset: CGFloat, animate: Bool) -> some View {
            let levels = Self.levels
            return Canvas { context, size in
                var bars = Path()
                for index in 0..<Int(size.width / 4) {
                    // 固定柱子的位置，插值采样让波峰向左流动，缓慢改变每组波峰的强弱。
                    let position = CGFloat(index) + offset
                    let sample = Int(position) % levels.count
                    let next = levels[(sample + 1) % levels.count]
                    let level = levels[sample] + (next - levels[sample]) * (position - floor(position))
                    let gain = animate ? 0.8 + 0.3 * sin(position * 0.17) : 1
                    let height = max(2, level * gain)
                    bars.addRect(CGRect(x: CGFloat(index) * 4, y: (size.height - height) / 2, width: 2, height: height))
                }
                context.fill(bars, with: .color(cyan))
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
