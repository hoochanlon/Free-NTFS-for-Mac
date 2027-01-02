import SwiftUI
import AppKit

/// 片名与闪回剧照共用画幅。缩放整幅画面，避免窗口变窄时重新断行或改变碎片轨迹。
struct HelpShatterTitle: View {
    static let canvasSize = CGSize(width: HelpImageLayout.width,
                                   height: HelpImageLayout.width / HelpImageLayout.flashbackAspectRatio)
    let source: String
    let highlights: HelpTextHighlights
    let intro: HelpShatterIntro?
    let font: NSFont
    private let lineBreak: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.isDialogBackgroundLocked) private var locked
    @State private var frame: HelpShatterFrame?

    private var firstFrame: HelpShatterFrame {
        guard let intro else { return .still }
        return HelpShatterFrame(progress: 0, phase: .intro(intro))
    }

    init(source: String, highlights: HelpTextHighlights, intro: HelpShatterIntro?, language: AppLanguage = L10n.language) {
        self.source = source
        self.highlights = highlights
        self.intro = intro
        // 只在创建标题时测量。动画各帧和缩放后的选区沿用这套字形与断句。
        let text = HelpInlineText.searchableString(source)
        let split = intro.flatMap { Self.lineBreak(in: text, intro: $0) }
        lineBreak = split
        font = Self.fittedFont(for: text, split: split, language: language)
    }

    private static func lineBreak(in text: NSString, intro: HelpShatterIntro) -> Int? {
        // 中日韩译文先说「梦想破灭」，片名另起一行；其余译文在片名后的分句前换行。
        let title = intro.cues[3]
        let end = NSMaxRange(title)
        guard end <= text.length else { return nil }
        if title.location > intro.words[1].location { return title.location }
        let rest = NSRange(location: end, length: text.length - end)
        let next = text.rangeOfCharacter(from: .alphanumerics, range: rest).location
        return next == NSNotFound ? nil : next
    }

    private static func fittedFont(for text: NSString, split: Int?, language: AppLanguage) -> NSFont {
        let chinese = language == .zhCN || language == .zhTW
        let width: NSFont.Width = chinese || language == .ja || language == .ko ? .standard : .compressed
        func face(_ size: Int) -> NSFont {
            .systemFont(ofSize: CGFloat(size), weight: chinese ? .medium : .heavy, width: width)
        }
        // 给闪回错位留出两侧边距，按较长的一行选取能容纳的最大字号。
        let available = canvasSize.width * 0.9
        let lines = split.map { [text.substring(to: $0), text.substring(from: $0)] } ?? [text as String]
        let strings = lines.map { $0.trimmingCharacters(in: .whitespaces) as NSString }
        var low = 14, high = 68
        while low < high {
            let size = (low + high + 1) / 2
            let font = face(size)
            let fits = strings.allSatisfy { $0.size(withAttributes: [.font: font]).width <= available }
            if fits { low = size } else { high = size - 1 }
        }
        return face(low)
    }

    var body: some View {
        let animate = !reduceMotion && activeState != .inactive && !locked && highlights.ranges.isEmpty
        let current = animate ? (frame ?? firstFrame) : .still
        let glowX = 0.5 + current.flashback.shift * 0.012
        GeometryReader { geometry in
            HelpMarkdownText(
                source: source, font: font, color: HelpShatterFrame.blood,
                lineSpacing: 3, alignment: .center, preferredLineBreak: lineBreak, highlights: highlights, shatter: current
            )
            .frame(width: Self.canvasSize.width, height: Self.canvasSize.height)
            .scaleEffect(geometry.size.width / Self.canvasSize.width, anchor: .topLeading)
        }
        .aspectRatio(HelpImageLayout.flashbackAspectRatio, contentMode: .fit)
        .background {
            EllipticalGradient(colors: [Color(red: 0.16, green: 0.012, blue: 0.019),
                                        Color(red: 0.042, green: 0.006, blue: 0.012)],
                               center: UnitPoint(x: glowX, y: 0.5), endRadiusFraction: 0.7)
                .overlay(Color(red: 0.031, green: 0.004, blue: 0.012).opacity(current.darkness))
        }
        .modifier(HelpInlineMediaStyle())
        .frame(maxWidth: HelpImageLayout.width)
        .frame(maxWidth: .infinity)
        .task(id: animate ? source : nil) {
            frame = nil
            guard animate else { return }
            let clock = ContinuousClock()
            let beat = HelpGlitchPlayback.interval
            let ticks = 108
            do {
                while !Task.isCancelled {
                    let opening = clock.now
                    var start = opening
                    if let intro {
                        typealias Timing = HelpShatterFrame.IntroTiming
                        for tick in 0..<Timing.total where Timing.needsFrame(at: tick) {
                            try await clock.sleep(until: opening + Timing.offset(at: tick))
                            frame = HelpShatterFrame(progress: Timing.progress(at: tick), phase: .intro(intro))
                        }
                        start = opening + Timing.offset(at: Timing.total)
                    }
                    let impact = start + beat / 3
                    // 完整片名蓄力 600 ms 后撞击。
                    let leadTicks = 18
                    for tick in 0..<leadTicks {
                        try await clock.sleep(until: start + (impact - start) * tick / leadTicks)
                        frame = HelpShatterFrame(progress: CGFloat(tick + 1) / CGFloat(leadTicks), phase: .tension)
                    }
                    // 撞击后的前 300 ms 以 60 fps 捕捉爆裂，余下的残影用 30 fps。
                    for tick in 0..<ticks where tick <= 18 || tick.isMultiple(of: 2) {
                        try await clock.sleep(until: impact + beat * tick / ticks)
                        // 有双行片名时，用 200 ms 黑场截断最后一次整句重聚。
                        if intro != nil, tick == ticks - 12 {
                            frame = .blackout
                            break
                        }
                        frame = HelpShatterFrame(progress: CGFloat(tick) / CGFloat(ticks))
                    }
                    let ending = impact + beat
                    if let intro {
                        typealias Timing = HelpShatterFrame.DissolveTiming
                        let phase = HelpShatterFrame.Phase.dissolve(intro)
                        for tick in 0..<Timing.total where tick == 0 || tick >= Timing.thaw {
                            try await clock.sleep(until: ending + Timing.offset(at: tick))
                            frame = HelpShatterFrame(progress: CGFloat(tick) / CGFloat(Timing.total), phase: phase)
                        }
                        try await clock.sleep(until: ending + Timing.offset(at: Timing.total))
                        frame = .blackout
                        try await clock.sleep(until: ending + Timing.offset(at: Timing.total) + .milliseconds(800))
                    } else {
                        try await clock.sleep(until: ending)
                        frame = .still
                        try await clock.sleep(until: start + beat * 3 / 2)
                    }
                }
            } catch { return }
        }
    }
}

/// 时间轴只驱动绘制，不改动 TextKit 字形、选区或换行。
struct HelpShatterFrame: Equatable {
    enum Phase: Equatable { case still, intro(HelpShatterIntro), tension, burst, dissolve(HelpShatterIntro), blackout }

    enum DissolveTiming {
        static let thaw = 12     // 双行闪回后定格 400 ms
        static let total = 117   // 3.9 s，随后停在黑场，不再重绘
        static func offset(at tick: Int) -> Duration { .seconds(1) * tick / 30 }
    }

    static let blackout = Self(progress: 0, phase: .blackout)

    fileprivate var darkness: Double {
        switch phase {
        case .blackout: return 1
        case .dissolve: return Double(ramp(0.46, 1))
        default: return 0
        }
    }

    /// 前奏独立按 60 fps 计时，放慢读词不影响后面整句的爆裂和闪回。
    enum IntroTiming {
        static let word = 54                 // 「巨献」「梦想」各 900 ms
        static let tremor = word + word / 2  // 「梦想」先静止半拍，再逐渐失稳
        static let impact = word * 2         // 「破灭的」撞上「梦想」
        static let tear = impact - 12        // 撞前 200 ms 错位、下压
        static let shatter = impact + 6      // 100 ms 裂纹贯穿「梦想」
        static let cleared = shatter + 15    // 250 ms 碎片飞散
        static let cracksComplete = shatter + 72 // 「破灭的」从击碎「梦想」起逐渐开裂 1.2 s
        static let title = cleared + 66      // 「破灭的」独留 1.1 s
        static let assemble = title + 72     // 单行片名特写 1.2 s
        static let total = assemble + 18     // 合句 300 ms

        static func offset(at tick: Int) -> Duration { .seconds(1) * tick / 60 }
        static func progress(at tick: Int) -> CGFloat { CGFloat(tick) / CGFloat(total) }

        // 将轮播每 65 ms 一拍的换片脉冲对齐到前奏帧，不单独启动计时器。
        static func flashbackStep(at tick: Int) -> Int {
            let elapsed = offset(at: max(0, tick - title))
            return min(Int(elapsed / HelpFlashbackTransition.interval), helpGlitchShifts.count - 1)
        }

        static func needsFrame(at tick: Int) -> Bool {
            if tick < tremor { return tick <= 8 || tick == word }
            if tick > cracksComplete && tick < title { return false }
            if tick <= title + 8 || tick >= assemble { return true }
            // 片名停稳后，裂口仍以 30 fps 颤动；换片脉冲也要准时换拍。
            return (tick - title).isMultiple(of: 2) || flashbackStep(at: tick) != flashbackStep(at: tick - 1)
        }
    }

    // 片名与《A Rusty Dream》歌词共用主色、暗红辉光和提亮色。
    static let blood = NSColor(srgbRed: 1, green: 0.105, blue: 0.125, alpha: 1)
    static let crimson = NSColor(srgbRed: 0.68, green: 0, blue: 0.065, alpha: 1)
    static let rim = NSColor(srgbRed: 1, green: 0.29, blue: 0.25, alpha: 1)
    private static let glint = NSColor(srgbRed: 1, green: 0.69, blue: 0.61, alpha: 1)

    static let still = Self(progress: 0, phase: .still)
    let progress: CGFloat
    var phase: Phase = .burst

    // 背景底光和 TextKit 画面只在片名特写入场时共用同一个换片脉冲。
    fileprivate var flashback: (shift: CGFloat, echo: CGFloat) {
        guard case .intro = phase, progress >= IntroTiming.progress(at: IntroTiming.title),
              progress < IntroTiming.progress(at: IntroTiming.assemble) else { return (0, 0) }
        let step = IntroTiming.flashbackStep(at: Int((progress * CGFloat(IntroTiming.total)).rounded()))
        let shift = helpGlitchShifts[step]
        return (shift, step >= HelpFlashbackTransition.echoStart ? HelpFlashbackTransition.echoOpacity(shift) : 0)
    }

    private func ramp(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
        let t = min(1, max(0, (progress - start) / (end - start)))
        return t * t * (3 - 2 * t)
    }

    // 同一块玻璃的切口、转向和粒子轨迹在各帧之间保持不变。
    private func noise(_ seed: Int) -> CGFloat {
        let n = sin(CGFloat(seed + 1) * 12.9898) * 43758.5453
        return n - floor(n)
    }

    /// 整幅面板共用一块玻璃。主裂口既是闪回时两半字形的切线，也是最后留下的亮边。
    private struct Fracture {
        let seam: [CGPoint]
        let facets: CGPath
        let edges: CGPath
        let glints: CGPath

        // nil 为整句闪回的切线；双行裂口从第三拍的静止形状（0 秒）开始失稳。
        init(in bounds: CGRect, stackedAt seconds: CGFloat? = nil) {
            let faces = CGMutablePath()
            let lines = CGMutablePath()
            let sparks = CGMutablePath()
            glints = sparks
            // 以 1000 × 100 构图，第三个数是切面在该处的厚度（pt），在折角处骤宽再收尖。
            @discardableResult
            func cut(_ vertices: [(CGFloat, CGFloat, CGFloat)]) -> [CGPoint] {
                let joints = vertices.map { x, y, depth -> (point: CGPoint, depth: CGFloat, flash: CGFloat) in
                    var point = CGPoint(x: bounds.minX + bounds.width * x / 1000, y: bounds.minY + bounds.height * y / 100)
                    guard let t = seconds, t > 0 else { return (point, depth, 0) }
                    // 用原坐标决定相位，分叉根部与主缝同步。慢速拉扯中穿插短促的反向弹跳。
                    let pull = sin(23 * t - 0.039 * x + 0.17 * y)
                    let jolt = sin(61 * t + 0.113 * x + 0.31 * y)
                    let snap = jolt * jolt * jolt
                    // 两端始终贴边，字间的振幅减半，避免切掉上下两行的笔画。
                    let gain: CGFloat = (380...630).contains(x) ? 0.5 : 1
                    if x > 0 && x < 1000 { point.x += gain * (1.5 * pull - 1.2 * snap) }
                    point.y += gain * (2.1 * pull + 1.8 * snap)
                    return (point, depth * (1 + 0.38 * snap), max(0, snap - 0.6))
                }
                let upper = joints.map(\.point)
                lines.addLines(between: upper)
                faces.addLines(between: upper)
                for i in upper.indices.reversed() {
                    let joint = joints[i]
                    faces.addLine(to: CGPoint(x: joint.point.x, y: joint.point.y + joint.depth))
                    if i > 0, joint.flash > 0 {
                        let dx = upper[i - 1].x - joint.point.x
                        let dy = upper[i - 1].y - joint.point.y
                        sparks.move(to: joint.point)
                        sparks.addLine(to: CGPoint(x: joint.point.x + dx * joint.flash, y: joint.point.y + dy * joint.flash))
                    }
                }
                faces.closeSubpath()
                return upper
            }
            if seconds != nil {
                // 双行片名中间是狭长的断面，两端翻起，右侧有一条几乎竖直的裂缝。
                seam = cut([
                    (0, 47, 4), (95, 43, 0.3), (108, 44, 1), (116, 38, 4), (134, 35, 5),
                    (213, 43, 2), (268, 49, 0.5), (322, 50, 1), (386, 49, 2), (402, 50, 0),
                    (434, 49, 3.5), (571, 49, 1.4), (622, 49, 0.6), (734, 49, 1), (750, 51, 2), (761, 46, 0),
                    (790, 25, 4), (806, 21, 0), (834, 13, 5), (900, 9, 1), (922, 14, 0.3),
                    (903, 61, 0.2), (940, 65, 3), (1000, 56, 4)
                ])
                cut([(213, 43, 2), (273, 51, 0.3), (337, 62, 0)])
                cut([(268, 49, 0), (253, 28, 0.8), (246, 24, 0)])
                cut([(409, 68, 0), (461, 73, 0.6), (532, 58, 2), (571, 49, 0)])
                cut([(790, 25, 0), (820, 22, 2), (834, 13, 0)])
                facets = faces
                edges = lines
                return
            }
            seam = cut([
                (0, 57, 3), (74, 68, 0.4), (103, 32, 4), (119, 30, 0.5), (169, 10, 2),
                (194, 15, 5), (247, 43, 0), (253, 42, 1), (365, 68, 0.3), (387, 66, 4),
                (395, 71, 1), (524, 51, 0.3), (541, 51, 2), (707, 46, 0.2), (748, 52, 3),
                (762, 51, 0), (840, 16, 4), (867, 19, 1), (925, 59, 0.4), (1000, 32, 3)
            ])
            cut([(74, 68, 1), (110, 72, 3), (141, 92, 0)])
            cut([(247, 43, 0), (278, 29, 1.6), (282, 31, 0), (313, 23, 0)])
            cut([(365, 68, 0), (352, 81, 4), (368, 78, 1), (524, 51, 0)])
            cut([(524, 51, 0.5), (577, 56, 0), (602, 55, 2), (654, 85, 0)])
            cut([(748, 52, 2), (793, 35, 0), (810, 34, 1.5), (840, 16, 0)])
            cut([(925, 59, 0), (904, 77, 3), (898, 75, 0.5), (865, 83, 0)])
            facets = faces
            edges = lines
        }
    }

    private func drawFracture(_ crack: Fracture, opacity: CGFloat, context: CGContext) {
        guard opacity > 0 else { return }
        let impact = phase == .burst ? 1 - ramp(0, 0.09) : 0
        context.saveGState()
        context.setAlpha(opacity)
        context.setLineJoin(.bevel)
        // 暗切口隔开同色的笔画和玻璃；爆裂后固定在原位，不随飞散的字形移动。
        context.addPath(crack.edges)
        context.setLineWidth(3)
        context.setStrokeColor(NSColor.black.withAlphaComponent(0.82).cgColor)
        context.strokePath()
        context.setShadow(offset: .zero, blur: 4 + 6 * impact, color: Self.crimson.cgColor)
        context.addPath(crack.facets)
        context.setFillColor(Self.blood.cgColor)
        context.fillPath()
        context.addPath(crack.edges)
        context.setLineWidth(0.9 + 1.6 * impact)
        context.setStrokeColor(impact > 0.5 ? Self.glint.cgColor : Self.rim.cgColor)
        context.strokePath()
        if !crack.glints.isEmpty {
            // 只让突然张开的局部断面闪亮，避免整条裂缝一起明灭。
            context.addPath(crack.glints)
            context.setLineWidth(1.4)
            context.setStrokeColor(Self.glint.cgColor)
            context.strokePath()
        }
        context.restoreGState()
    }

    /// 单词特写与完整片名共用笔画错位，裂痕由各自的时间轴单独控制。
    @MainActor
    private func drawTension(_ glyphs: NSRange, in rect: CGRect, origin: CGPoint,
                             layout: NSLayoutManager, context: CGContext, progress: CGFloat, twist: CGFloat = 0) {
        // 频率和振幅一起上升，窄带与主体反向抖动，仍能读出整行文字。
        let strain = progress * progress
        let wave = sin(2 * CGFloat.pi * (1.25 * progress + 2.5 * strain))
        let shift = wave * (0.4 + 1.5 * strain)
        let spread = 0.8 + 2.4 * strain
        let cut = (rect.minY + rect.height * (0.46 + 0.12 * wave)).rounded()
        let bottom = cut + (rect.height * 0.16).rounded()
        let clip = context.boundingBoxOfClipPath
        func strip(_ start: CGFloat, _ end: CGFloat, dx: CGFloat, shear: CGFloat = 0) {
            // 整词切开后，每块只重绘与自身切面相交的弯曲笔画。
            guard start < clip.maxY, end > clip.minY else { return }
            context.saveGState()
            context.clip(to: CGRect(x: rect.minX - 12, y: start, width: rect.width + 24, height: end - start))
            if shear != 0 {
                context.concatenate(CGAffineTransform(a: 1, b: 0, c: shear, d: 1, tx: -start * shear, ty: 0))
            }
            let point = CGPoint(x: origin.x + dx, y: origin.y)
            for sign: CGFloat in [-1, 1] {
                context.setShadow(offset: CGSize(width: sign * spread, height: 0), blur: 0,
                                  color: sign < 0 ? Self.crimson.cgColor : Self.rim.cgColor)
                layout.drawGlyphs(forGlyphRange: glyphs, at: point)
            }
            context.restoreGState()
        }
        // 只在「梦想」后半拍让一道 S 形弯曲沿笔画向下移动。相邻小段共享边界位移，避免阶梯状断层。
        func band(_ start: CGFloat, _ end: CGFloat, dx: CGFloat) {
            guard twist > 0 else { return strip(start, end, dx: dx) }
            func bend(_ y: CGFloat) -> CGFloat {
                let position = (y - rect.minY) / rect.height
                return rect.height * 0.07 * twist * sin(2 * .pi * (position - twist))
            }
            var y = start
            while y < end {
                let next = min(y + rect.height / 12, end)
                let offset = bend(y)
                strip(y, next, dx: dx + offset, shear: (bend(next) - offset) / (next - y))
                y = next
            }
        }
        band(rect.minY, cut, dx: shift)
        band(cut, bottom, dx: -3 * shift)
        band(bottom, rect.maxY, dx: shift)
    }

    /// 在整词的特写坐标中切割，让两个字及跨行拼回的译文共享同一组断口。
    private func drawTornDream(in box: CGRect, bounds: CGRect, context: CGContext, paint: () -> Void) {
        let tick = Int((progress * CGFloat(IntroTiming.total)).rounded()) - IntroTiming.tear
        // 临界时只横向错位，不提前拉断；接触后才让四块笔画沿断口分离。
        let force: CGFloat = tick < 4 ? 0.55 : (tick < 7 ? 0.28 : 0.68)
        let slide = min(box.height * 0.20, (bounds.width - box.width) * 0.30) * force
        let gap = box.height * 0.05 * ramp(IntroTiming.progress(at: IntroTiming.impact),
                                           IntroTiming.progress(at: IntroTiming.shatter))
        let left = box.minX - box.height * 0.2
        let right = box.maxX + box.height * 0.2
        func cut(_ start: CGFloat, _ end: CGFloat) -> (left: CGPoint, right: CGPoint) {
            (CGPoint(x: left, y: box.minY + start * box.height),
             CGPoint(x: right, y: box.minY + end * box.height))
        }
        let edges = [cut(0, 0), cut(0.25, 0.36), cut(0.5, 0.5), cut(0.64, 0.75), cut(1, 1)]
        let offsets: [CGFloat] = [0.85, -1, 1, -0.8]
        for (index, offset) in offsets.enumerated() {
            let top = edges[index], bottom = edges[index + 1]
            context.saveGState()
            // 先平移再裁切，笔画与切面一起移动，断口间露出背景而不是原字的残影。
            context.translateBy(x: slide * offset, y: gap * (CGFloat(index) - 1.5))
            context.beginPath()
            context.addLines(between: [top.left, top.right, bottom.right, bottom.left])
            context.closePath()
            context.clip()
            paint()
            context.restoreGState()
        }
    }

    /// 撞击前后使用相同的错位笔画。以整词为单位开裂，避免跨行译文各自爆炸。
    @MainActor
    private func drawDream(in box: CGRect, bounds: CGRect, seed: Int, context: CGContext, paint: (CGContext) -> Void) {
        typealias Timing = IntroTiming
        let at = Timing.progress(at:)
        func slices(in target: CGContext) {
            drawTornDream(in: box, bounds: bounds, context: target) { paint(target) }
        }
        guard progress >= at(Timing.impact) else { return slices(in: context) }

        // 留出错位笔画和切面间隙，开裂与飞散共用同一片玻璃和撞击点。
        let glass = box.insetBy(dx: -box.height * 0.2, dy: -box.height * 0.08).integral
        if progress < at(Timing.shatter) {
            let amount = ramp(at(Timing.impact), at(Timing.shatter))
            drawCrackingText(in: glass, seed: seed, from: .top, amount: amount, context: context) { slices(in: context) }
            return
        }
        // 每帧只绘制一次扭曲后的字形，各碎片从原处取样，不再重画整词。
        guard let layer = CGLayer(context, size: glass.size, auxiliaryInfo: nil), let source = layer.context else { return }
        source.translateBy(x: -glass.minX, y: -glass.minY)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: source, flipped: true)
        slices(in: source)
        NSGraphicsContext.restoreGraphicsState()
        let elapsed = (progress - at(Timing.shatter)) / (at(Timing.cleared) - at(Timing.shatter))
        Self(progress: elapsed * 0.58).drawShards(in: glass, seed: seed, context: context, thrust: bounds.width * 0.15) {
            context.draw(layer, at: glass.origin)
        }
    }

    /// 特写和水溶共用同一个字形变换。跨行的译文也拼回一行，不重新排版。
    @MainActor
    private func drawWords(_ intro: HelpShatterIntro, in bounds: CGRect, origin: CGPoint,
                           layout: NSLayoutManager, container: NSTextContainer, context: CGContext) {
        let all = layout.glyphRange(for: container)
        guard progress < 1, let storage = layout.textStorage,
              intro.words.allSatisfy({ NSMaxRange($0) <= storage.length }) else {
            layout.drawGlyphs(forGlyphRange: all, at: origin)
            return
        }
        typealias Timing = IntroTiming
        let at = Timing.progress(at:)
        let water: HelpShatterWater?
        if case .dissolve = phase {
            water = HelpShatterWater(bounds: bounds, progress: progress)
        } else {
            water = nil
        }
        let ranges = water == nil ? intro.cues : intro.words
        let words = ranges.map { layout.glyphRange(forCharacterRange: $0, actualCharacterRange: nil) }
        let join = water == nil ? ramp(at(Timing.assemble), 1) : 0
        func closeUp(_ glyphs: NSRange, center: CGPoint, height: CGFloat, stretch: CGFloat = 1) {
            var fragments: [(NSRange, CGRect)] = []
            layout.enumerateLineFragments(forGlyphRange: glyphs) { _, _, _, line, _ in
                let part = NSIntersectionRange(glyphs, line)
                let rect = layout.boundingRect(forGlyphRange: part, in: container)
                if !rect.isEmpty { fragments.append((part, rect.offsetBy(dx: origin.x, dy: origin.y))) }
            }
            let width = fragments.reduce(CGFloat.zero) { $0 + $1.1.width }
            guard width > 0, let lineHeight = fragments.map({ $0.1.height }).max() else { return }
            let scale = min(height / lineHeight, bounds.width * 0.88 / (width * stretch))
            let size = CGSize(width: width * scale * stretch, height: lineHeight * scale)
            let box = CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                             width: size.width, height: size.height)
            func paint(in context: CGContext) {
                var x = box.minX
                for (part, rect) in fragments {
                    let midX = x + rect.width * scale * stretch / 2
                    context.saveGState()
                    context.translateBy(x: midX + (rect.midX - midX) * join, y: center.y + (rect.midY - center.y) * join)
                    context.scaleBy(x: scale * stretch * (1 - join) + join, y: scale * (1 - join) + join)
                    context.translateBy(x: -rect.midX, y: -rect.midY)
                    drawPart(part, rect: rect, context: context)
                    context.restoreGState()
                    x += rect.width * scale * stretch
                }
            }
            func drawPart(_ part: NSRange, rect: CGRect, context: CGContext) {
                if glyphs == words[1], progress >= at(Timing.tremor) {
                    // 撞击时冻结弯曲的笔画，裂纹和飞散都从这一帧延续。
                    let elapsed = min(1, (progress - at(Timing.tremor)) / (at(Timing.impact) - at(Timing.tremor)))
                    drawTension(part, in: rect, origin: origin, layout: layout, context: context,
                                progress: elapsed * 0.8, twist: elapsed)
                } else {
                    layout.drawGlyphs(forGlyphRange: part, at: origin)
                }
            }
            if let water {
                let upper = glyphs == words[3]
                let word = (storage.string as NSString).substring(with: intro.words[3])
                let radical = upper && word.hasPrefix("泡") ? box.width * 0.25 / CGFloat(word.count) : 0
                water.drawInk(in: box, upper: upper, radical: radical, context: context, paint: paint)
            } else if glyphs == words[1], progress >= at(Timing.tear) {
                drawDream(in: box, bounds: bounds, seed: glyphs.location, context: context, paint: paint)
            } else if glyphs == words[2], progress >= at(Timing.shatter) {
                // 「梦想」炸开后，反震才让「破灭的」从中心开裂；闪回沿用最终的断口。
                let elapsed = (progress - at(Timing.shatter)) / (at(Timing.cracksComplete) - at(Timing.shatter))
                drawCrackingText(in: box, seed: glyphs.location, from: .center, amount: min(1, elapsed), context: context) {
                    paint(in: context)
                }
            } else {
                paint(in: context)
            }
        }

        // 顶部的「破灭的」先砸向「梦想」，再移至中心；一次完整停留后才切入片名。
        if water == nil, progress < at(Timing.title) {
            let center = CGPoint(x: bounds.midX, y: bounds.midY)
            if progress < at(Timing.word) {
                let kick = 1 - ramp(0, at(8))
                closeUp(words[0], center: center, height: bounds.height * (0.78 + 0.16 * kick))
                return
            }
            context.saveGState()
            defer { context.restoreGState() }
            context.clip(to: bounds)
            if progress < at(Timing.cleared) {
                let load = ramp(at(Timing.tear), at(Timing.impact))
                let target = CGPoint(x: center.x, y: center.y + bounds.height * 0.18 * load)
                closeUp(words[1], center: target, height: bounds.height * (0.78 - 0.20 * load))
            }
            guard progress >= at(Timing.tear) else { return }
            if progress >= at(Timing.impact) {
                // 撞击闪光和贯穿面板的裂口留在后方，不切开施力的字。
                let shock = Self(progress: (progress - at(Timing.impact)) * CGFloat(Timing.total) / 60)
                shock.drawFracture(Fracture(in: bounds, stackedAt: 0), opacity: 1, context: context)
            }
            let drop = ramp(at(Timing.tear), at(Timing.impact - 4))
            let hit = ramp(at(Timing.impact - 4), at(Timing.impact))
            let drive = ramp(at(Timing.shatter - 2), at(Timing.shatter + 5))
            let settle = ramp(at(Timing.shatter + 5), at(Timing.cleared))
            let y = -0.21 + 0.37 * drop + 0.08 * hit + 0.30 * drive - 0.04 * settle
            let height = 0.34 + 0.13 * hit + 0.41 * drive - 0.10 * settle
            closeUp(words[2], center: CGPoint(x: center.x, y: bounds.minY + bounds.height * y),
                    height: bounds.height * height)
            return
        }

        if let water {
            // 只有水溶终幕才将片名分列在裂口上下两侧。
            context.saveGState()
            context.clip(to: bounds)
            let offset = min(bounds.width * 0.06, bounds.height * 0.05)
            for index in 3...4 {
                let side: CGFloat = index == 3 ? -1 : 1
                let center = CGPoint(x: bounds.midX + side * offset, y: bounds.midY + side * bounds.height * 0.25)
                closeUp(words[index], center: center, height: bounds.height * 0.5, stretch: 1.28)
            }
            let glass = Fracture(in: bounds, stackedAt: 0)
            drawFracture(glass, opacity: 1 - water.thaw, context: context)
            water.drawSurface(from: glass.seam, context: context)
            context.restoreGState()
            return
        }
        let (shift, echoOpacity) = flashback
        let elapsed = (progress - at(Timing.title)) * CGFloat(Timing.total) / 60
        let glass = Fracture(in: bounds, stackedAt: elapsed)
        HelpFlashbackTransition.drawLayer(in: bounds, shift: shift, context: context) {
            closeUp(words[3], center: CGPoint(x: bounds.midX, y: bounds.midY), height: bounds.height * 0.78)
            drawFracture(glass, opacity: 1 - join, context: context)
        }
        if echoOpacity > 0 {
            context.saveGState()
            context.clip(to: bounds)
            context.setAlpha(echoOpacity)
            context.translateBy(x: -shift, y: 0)
            HelpFlashbackTransition.drawLayer(in: bounds, shift: -shift, context: context, isEcho: true) {
                closeUp(words[2], center: CGPoint(x: bounds.midX, y: bounds.midY), height: bounds.height * 0.78)
            }
            context.restoreGState()
        }
        guard join > 0 else { return }

        // 最后 300 ms：片名缩回句内，前三拍的字形依次从上下两侧归位。
        for (index, word) in words.prefix(3).enumerated() {
            let start = Timing.assemble + 2 + index * 3
            let arrival = ramp(at(start), at(start + 10))
            let dy = (index == 1 ? 1 : -1) * bounds.height * 0.32 * (1 - arrival)
            context.saveGState()
            context.setAlpha(arrival)
            layout.drawGlyphs(forGlyphRange: word, at: CGPoint(x: origin.x, y: origin.y + dy))
            context.restoreGState()
        }
        // 补齐未分入特写的连接词和标点，不重复绘制已归位的字形。
        context.saveGState()
        context.setAlpha(ramp(at(Timing.total - 6), 1))
        var cursor = all.location
        for word in words.sorted(by: { $0.location < $1.location }) {
            if word.location > cursor {
                layout.drawGlyphs(forGlyphRange: NSRange(location: cursor, length: word.location - cursor), at: origin)
            }
            cursor = NSMaxRange(word)
        }
        if cursor < NSMaxRange(all) {
            layout.drawGlyphs(forGlyphRange: NSRange(location: cursor, length: NSMaxRange(all) - cursor), at: origin)
        }
        context.restoreGState()
    }

    @MainActor
    func draw(in bounds: CGRect, origin: CGPoint, layout: NSLayoutManager, container: NSTextContainer, context: CGContext) {
        switch phase {
        case .blackout: return
        case .dissolve where progress >= 1: return
        case .intro(let intro), .dissolve(let intro):
            drawWords(intro, in: bounds, origin: origin, layout: layout, container: container, context: context)
            return
        case .tension, .burst, .still: break
        }
        let darkEdge = Self.crimson.cgColor
        let brightEdge = Self.rim.cgColor
        let all = layout.glyphRange(for: container)
        if phase == .still || (phase == .burst && progress >= 1) {
            layout.drawGlyphs(forGlyphRange: all, at: origin)
            return
        }
        let crack = Fracture(in: bounds)
        let crackOpacity = phase == .tension ? 0.5 * ramp(0.6, 1) : 1 - ramp(0.91, 1)
        defer { drawFracture(crack, opacity: crackOpacity, context: context) }
        if phase == .burst && progress >= 0.58 {
            // 先空出约 230 ms，只留裂痕。标题放大闪回四帧，再切回同一块空玻璃。
            let split: CGFloat
            switch progress {
            case 0.70..<0.74: split = 1
            case 0.74..<0.77: split = -0.6
            case 0.9...: split = 0.38 * (1 - ramp(0.9, 1))
            default: return
            }
            // 整句接近满宽时，横向错位和放大共用两侧留白，纵向仍保留闪回的冲击。
            let halfWidth = layout.usedRect(for: container).width / 2
            let margin = max(0, bounds.width / 2 - halfWidth - 2)
            let shift = min(14, margin / 2)
            let zoomX = 1 + min(0.2, (margin - shift) / max(1, halfWidth)) * abs(split)
            let zoomY = 1 + 0.2 * abs(split)
            for sign: CGFloat in [-1, 1] {
                context.saveGState()
                // 先固定切口，再让两块玻璃中的字形朝相反方向跳动。
                let edge = sign < 0 ? bounds.minY : bounds.maxY
                context.beginPath()
                context.addLines(between: crack.seam)
                context.addLine(to: CGPoint(x: bounds.maxX, y: edge))
                context.addLine(to: CGPoint(x: bounds.minX, y: edge))
                context.closePath()
                context.clip()
                context.translateBy(x: bounds.midX + sign * split * shift, y: bounds.midY + sign * abs(split) * 3)
                context.scaleBy(x: zoomX, y: zoomY)
                context.translateBy(x: -bounds.midX, y: -bounds.midY)
                layout.drawGlyphs(forGlyphRange: all, at: origin)
                context.restoreGState()
            }
            return
        }
        layout.enumerateLineFragments(forGlyphRange: all) { _, used, _, glyphs, _ in
            guard !used.isEmpty else { return }
            let rect = used.offsetBy(dx: origin.x, dy: origin.y)
            if phase == .tension {
                drawTension(glyphs, in: rect, origin: origin, layout: layout, context: context, progress: progress)
                return
            }
            // 碎片散去前，最后两道血色残影朝相反方向拉开。
            let echo = ramp(0, 0.04) * (1 - ramp(0.14, 0.42))
            let spread = 1 + ramp(0, 0.16) * 8 + ramp(0.16, 0.42) * 7
            for sign: CGFloat in [-1, 1] where echo > 0 {
                context.saveGState()
                context.setAlpha(0.18 * echo)
                context.setShadow(offset: CGSize(width: sign * 2, height: 0), blur: spread / 5,
                                  color: sign < 0 ? darkEdge : brightEdge)
                let point = CGPoint(x: origin.x + sign * spread, y: origin.y - sign * spread / 4)
                layout.drawGlyphs(forGlyphRange: glyphs, at: point)
                context.restoreGState()
            }
            drawShards(in: rect, seed: glyphs.location, context: context) {
                layout.drawGlyphs(forGlyphRange: glyphs, at: origin)
            }
        }
    }

    // 相邻玻璃共用倾斜的边。开裂和炸开使用同一批撞击点，切口不会在爆裂时换位置。
    private func forEachGlassCell(in rect: CGRect, seed: Int, _ visit: (Int, [CGPoint], CGPoint) -> Void) {
        let count = max(1, Int((rect.width / (rect.height * 0.72)).rounded()))
        let width = rect.width / CGFloat(count)
        func edge(_ index: Int, top: Bool) -> CGPoint {
            let jitter = (index == 0 || index == count) ? 0 : noise(seed + index * 2 + (top ? 0 : 1)) - 0.5
            return CGPoint(x: rect.minX + (CGFloat(index) + jitter * 0.6) * width,
                           y: top ? rect.minY : rect.maxY)
        }
        for column in 0..<count {
            let corners = [edge(column, top: true), edge(column + 1, top: true),
                           edge(column + 1, top: false), edge(column, top: false)]
            let impact = CGPoint(x: rect.minX + width * (CGFloat(column) + 0.5),
                                 y: rect.minY + rect.height * (0.24 + 0.52 * noise(seed + column)))
            visit(column, corners, impact)
        }
    }

    private enum CrackOrigin { case top, center }

    @MainActor
    private func drawCrackingText(in rect: CGRect, seed: Int, from origin: CrackOrigin, amount: CGFloat,
                                  context: CGContext, drawText: () -> Void) {
        let cuts = CGMutablePath()
        func extend(from a: CGPoint, to b: CGPoint, startingAt delay: CGFloat) {
            let length = min(1, (amount - delay) / 0.4)
            guard length > 0 else { return }
            cuts.move(to: a)
            cuts.addLine(to: CGPoint(x: a.x + (b.x - a.x) * length, y: a.y + (b.y - a.y) * length))
        }
        forEachGlassCell(in: rect, seed: seed) { column, corners, impact in
            let distance = abs(impact.x - rect.midX) / rect.width
            for (side, corner) in corners.enumerated() {
                let jitter = noise(seed + column * 4 + side) * 0.055
                switch origin {
                case .top:
                    // 「梦想」先从上沿劈入，再从撞击点向下分叉。
                    let delay = distance * 0.55 + jitter
                    if side < 2 {
                        extend(from: corner, to: impact, startingAt: delay - 0.12)
                    } else {
                        extend(from: impact, to: corner, startingAt: delay + 0.26)
                    }
                case .center:
                    // 「破灭的」从中间往两侧传递，每个撞击点依次裂向四角。
                    let delay = distance * 0.9 - 0.22 + CGFloat(side) * 0.105 + jitter
                    extend(from: impact, to: corner, startingAt: delay)
                }
            }
            if column > 0 {
                // 开裂后段，沿相邻碎片共用的边把裂口连起来。
                extend(from: corners[0], to: corners[3], startingAt: 0.45 + noise(seed + column) * 0.15)
            }
        }

        // 在独立字形层内切掉笔画，留下两侧的反光，不擦除下方背景。
        let gap = rect.height * (0.009 + 0.029 * amount * amount)
        context.beginTransparencyLayer(in: rect, auxiliaryInfo: nil)
        drawText()
        context.saveGState()
        context.setBlendMode(.sourceAtop)
        context.setStrokeColor(Self.glint.withAlphaComponent(0.55).cgColor)
        context.setLineWidth(gap + rect.height * 0.016)
        context.addPath(cuts)
        context.strokePath()
        context.setBlendMode(.clear)
        context.setLineWidth(gap)
        context.addPath(cuts)
        context.strokePath()
        context.restoreGState()
        context.endTransparencyLayer()
    }

    @MainActor
    private func drawShards(in rect: CGRect, seed: Int, context: CGContext, thrust: CGFloat = 0, drawText: () -> Void) {
        // 撞击瞬间断面反白，随后只保留碎片边缘的反光。
        let flash = 1 - ramp(0.01, 0.065)
        forEachGlassCell(in: rect, seed: seed) { column, corners, impact in
            for side in corners.indices {
                let a = corners[side], b = corners[(side + 1) % 4]
                let center = CGPoint(x: (a.x + b.x + impact.x) / 3, y: (a.y + b.y + impact.y) / 3)
                let id = (seed + column * 4 + side) * 13
                let distance = (center.x - rect.midX) / rect.width
                // 冲击从行中心传到两端只用一帧。起速最高，约 100 ms 飞完一半行程。
                let age = max(0, progress - abs(distance) * 0.018)
                let flight = 1 - exp(-16 * age)
                let lifetime = 0.32 + noise(id) * 0.10
                let opacity = 1 - ramp(lifetime - 0.21, lifetime)
                // 下砸时额外向两侧掀开碎片，给落到中心的「破灭的」让位。
                let push = distance < 0 ? -thrust : thrust
                let dx = (push + distance * 142 + (noise(id + 1) - 0.5) * 56) * flight
                let lift = (center.y - rect.midY) * 1.7 + (noise(id + 2) - 0.5) * 27
                let dy = lift * flight + 58 * age * age
                let tint = noise(id + 3) < 0.5 ? Self.blood : Self.rim
                if opacity > 0 {
                    let spin = (noise(id + 4) - 0.5) * (2.4 * flight + 13 * age)
                    let face = abs(cos(spin))
                    context.saveGState()
                    context.translateBy(x: center.x + dx, y: center.y + dy)
                    context.rotate(by: spin)
                    context.scaleBy(x: 0.15 + 0.85 * face, y: 1)
                    context.translateBy(x: -center.x, y: -center.y)
                    context.beginPath()
                    context.addLines(between: [a, impact, b])
                    context.closePath()
                    context.clip()
                    context.setAlpha(opacity)
                    drawText()
                    // 翻到侧面时反光增强，撞击瞬间切口发亮，随后只剩血红色的棱边。
                    let glint = 1 - face
                    context.setFillColor(tint.withAlphaComponent(0.10 + 0.3 * glint).cgColor)
                    context.fill(rect)
                    context.setStrokeColor(tint.cgColor)
                    context.setLineWidth(1.3 + flash * 2)
                    context.strokeLineSegments(between: [a, impact, impact, b])
                    context.setAlpha(opacity * max(flash, glint))
                    context.setStrokeColor(Self.glint.cgColor)
                    context.setLineWidth(1 + flash)
                    context.strokeLineSegments(between: [a, impact, impact, b])
                    context.restoreGState()
                }

                // 碎片在消融时分裂为离散光点，每个光点只在格点间跃迁。
                let dust = ramp(lifetime - 0.17, lifetime - 0.06) * (1 - ramp(lifetime, lifetime + 0.16))
                guard dust > 0 else { continue }
                context.saveGState()
                context.setFillColor(tint.cgColor)
                for i in 0..<3 {
                    let key = id + 5 + 2 * i
                    let x = center.x + dx + (noise(key) - 0.5) * 42 * flight
                    let y = center.y + dy + (noise(key + 1) - 0.5) * 24 * flight
                    let size = 1 + noise(key) * 1.5
                    context.setAlpha(dust * (0.55 + 0.45 * sin(progress * 55 + CGFloat(key))))
                    context.fill(CGRect(x: (x / 2).rounded() * 2, y: (y / 2).rounded() * 2,
                                        width: size, height: size))
                }
                context.restoreGState()
            }
        }
    }
}
