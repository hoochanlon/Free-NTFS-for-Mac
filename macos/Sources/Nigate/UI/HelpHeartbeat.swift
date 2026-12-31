import SwiftUI

extension HelpRadioWaveform {
    /// 以每秒约 30 个的 PCM 峰值找局部重音。横坐标为最近 3.6 秒，右端是播放头。
    func heartbeat(at time: TimeInterval) -> [CGPoint] {
        guard secondsPerPeak.isFinite, secondsPerPeak > 0, !peaks.isEmpty,
              time.isFinite, time >= 0, time <= Double(peaks.count) * secondsPerPeak else { return [] }
        let head = time / secondsPerPeak
        let span = 3.6 / secondsPerPeak
        let first = Int(head - span) - 1
        let last = Int(head) + 1
        let radius = 7
        // 小幅下探、陡升、反冲、回落。尖峰落在重音本身，而非计时器节拍上。
        let pulse: [CGFloat] = [-0.16, 1, -0.52, 0.06, 0, 0.19, 0.08]
        let crest = 1
        let candidates = (first - (pulse.count - crest - 1))...(last + crest)
        let start = candidates.lowerBound - radius
        let end = candidates.upperBound + radius
        func amplitude(_ i: Int) -> CGFloat {
            guard peaks.indices.contains(i) else { return 0 }
            return min(1, CGFloat(max(peaks[i].high, -peaks[i].low)))
        }
        // 与此前约 100 ms 的强度比较，避免持续的高音量画成一整排尖刺。
        let attacks = (start...end).map { i -> CGFloat in
            let before = (amplitude(i - 1) + amplitude(i - 2) + amplitude(i - 3)) / 3
            return max(0, amplitude(i) - before)
        }
        var offsets = Array(repeating: CGFloat.zero, count: last - first + 1)
        for i in candidates {
            let j = i - start
            let attack = attacks[j]
            guard attack > 0.025,
                  !attacks[(j - radius)..<j].contains(where: { $0 >= attack }),
                  !attacks[(j + 1)...(j + radius)].contains(where: { $0 > attack }) else { continue }
            let height = min(1, amplitude(i) * 0.64 + attack * 1.5)
            for (k, factor) in pulse.enumerated() {
                let index = i - first + k - crest
                if offsets.indices.contains(index) { offsets[index] += height * factor }
            }
        }
        // 按音频时间平移整条轨迹，在右端插值，暂停或反向跳转都不依赖上一帧。
        var points: [CGPoint] = []
        points.reserveCapacity(offsets.count)
        for i in first...last {
            let ripple = (amplitude(i) - amplitude(i - 1)) * 0.22
            let y = max(-1, min(1, offsets[i - first] + ripple))
            let x = 1 + (Double(i) - head) / span
            if x >= 1, let previous = points.last {
                let fraction = (1 - previous.x) / (x - previous.x)
                points.append(CGPoint(x: 1, y: (1 - fraction) * previous.y + fraction * y))
                break
            }
            points.append(CGPoint(x: x, y: y))
        }
        return points
    }
}

struct HelpHeartbeat: View {
    let waveform: HelpRadioWaveform
    let time: TimeInterval
    let color: Color

    var body: some View {
        Canvas { context, size in
            let trace = waveform.heartbeat(at: time)
            guard let head = trace.last else { return }
            let thickness = min(2, max(1.2, size.height * 0.04))
            func point(_ sample: CGPoint) -> CGPoint {
                CGPoint(x: sample.x * (size.width - 5), y: size.height * (0.54 - 0.44 * sample.y))
            }
            var path = Path()
            path.addLines(trace.map(point))
            let ink = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [.clear, color.opacity(0.45), color, color, Color(red: 1, green: 0.55, blue: 0.46)]),
                startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
            context.addFilter(.shadow(color: color.opacity(0.85), radius: 2.5 * thickness))
            context.stroke(path, with: ink, style: StrokeStyle(lineWidth: thickness, lineCap: .round, lineJoin: .round))
            let tip = point(head)
            let r = thickness * 1.6
            context.fill(Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: 2 * r, height: 2 * r)),
                         with: .color(.white))
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
