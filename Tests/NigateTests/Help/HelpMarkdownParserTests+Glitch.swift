import AppKit
import XCTest
@testable import Nigate

extension HelpMarkdownParserTests {
    @MainActor
    func testShatterDispersesAndRestoresTheSameGlyphsWithoutRelayout() throws {
        let title = "巨献梦想破灭的泡影之城"
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineSpacing = 3
        let intro = try XCTUnwrap(HelpShatterIntro(title: title, marker: "<!-- shatter: 巨献 | 梦想 | 破灭的 | 泡影 | 之城 -->"))
        let font = HelpShatterTitle(source: title, highlights: HelpTextHighlights(), intro: intro, language: .zhCN).font
        XCTAssertEqual(font, NSFont.systemFont(ofSize: 68, weight: .medium))
        let text = NSTextStorage(string: title, attributes: [
            .font: font,
            .paragraphStyle: style, .foregroundColor: HelpShatterFrame.blood
        ])
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: HelpImageLayout.width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 10
        layout.addTextContainer(container)
        text.addLayoutManager(layout)
        layout.ensureLayout(for: container)
        let bounds = layout.usedRect(for: container)
        let canvas = CGRect(origin: .zero, size: HelpShatterTitle.canvasSize)
        XCTAssertEqual(canvas.width, HelpImageLayout.width)
        XCTAssertEqual(canvas.height, canvas.width / 2)
        XCTAssertTrue((0.8...0.96).contains(bounds.width / canvas.width))
        XCTAssertTrue((0.5...0.8).contains(bounds.height / canvas.height))
        let context = try XCTUnwrap(CGContext(data: nil, width: Int(canvas.width), height: Int(canvas.height), bitsPerComponent: 8,
                                              bytesPerRow: Int(canvas.width) * 4, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        context.translateBy(x: 0, y: canvas.height)
        context.scaleBy(x: 1, y: -1)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        let origin = CGPoint(x: 0, y: (CGFloat(context.height) - bounds.height) / 2)
        func alpha(_ progress: CGFloat?, phase: HelpShatterFrame.Phase = .burst) -> [UInt8] {
            context.clear(canvas)
            if let progress {
                HelpShatterFrame(progress: progress, phase: phase).draw(
                    in: canvas, origin: origin,
                    layout: layout, container: container, context: context
                )
            } else {
                layout.drawGlyphs(forGlyphRange: layout.glyphRange(for: container), at: origin)
            }
            return stride(from: 3, to: context.width * context.height * 4, by: 4).map { pixels[$0] }
        }
        let intact = alpha(nil)
        XCTAssertTrue(alpha(0, phase: .still) == intact)
        typealias Timing = HelpShatterFrame.IntroTiming
        func cue(_ tick: Int) -> [UInt8] {
            XCTAssertTrue(Timing.needsFrame(at: tick))
            return alpha(Timing.progress(at: tick), phase: .intro(intro))
        }
        XCTAssertEqual(Timing.offset(at: Timing.word), .milliseconds(900))
        XCTAssertEqual(Timing.offset(at: Timing.tremor - Timing.word), .milliseconds(450))
        XCTAssertEqual(Timing.offset(at: Timing.impact - Timing.word), .milliseconds(900))
        XCTAssertEqual(Timing.offset(at: Timing.shatter - Timing.impact), .milliseconds(100))
        XCTAssertEqual(Timing.offset(at: Timing.cleared - Timing.shatter), .milliseconds(250))
        XCTAssertEqual(Timing.offset(at: Timing.cracksComplete - Timing.shatter), .milliseconds(1200))
        XCTAssertEqual(Timing.offset(at: Timing.title - Timing.cleared), .milliseconds(1100))
        XCTAssertEqual(Timing.offset(at: Timing.assemble - Timing.title), .milliseconds(1200))
        // 「梦想」先静止，再逐帧抖动；切到第三拍才允许裂口延伸至画面边缘。
        let dream = cue(Timing.word)
        XCTAssertTrue(dream == alpha(Timing.progress(at: Timing.tremor - 1), phase: .intro(intro)))
        XCTAssertTrue((Timing.tremor...Timing.cracksComplete).allSatisfy { Timing.needsFrame(at: $0) })
        let trembling = cue(Timing.tremor + 2)
        let unstable = cue(Timing.impact - 1)
        // 错位前先出现 S 形扭曲，排除整字平移与中间的故障窄带。
        func bend(_ frame: [UInt8], at percent: Int) throws -> Int {
            func center(around row: Int) throws -> Int {
                let area = ((row - 4) * context.width)..<((row + 4) * context.width)
                let columns = area.filter { frame[$0] > 128 }.map { $0 % context.width }
                return try (XCTUnwrap(columns.min()) + XCTUnwrap(columns.max())) / 2
            }
            let y = context.height * percent / 100
            return try center(around: y) - center(around: context.height - y)
        }
        let twisted = cue(Timing.tear - 1)
        XCTAssertLessThan(try bend(twisted, at: 30), try bend(dream, at: 30) - 2)
        // 「梦想」先错位但不散开；撞击前上方已出现「破灭的」，下方仍有连续的笔画。
        let torn = cue(Timing.tear)
        let descending = cue(Timing.impact - 4)
        let roof = 0..<(context.width * context.height / 12)
        let midX = context.width / 2
        let seamY = Int((CGFloat(context.height) * 0.68).rounded())
        let seam = (seamY - 1...seamY).flatMap { row in
            ((midX - 55)..<(midX + 55)).map { row * context.width + $0 }
        }
        XCTAssertTrue(torn[roof].allSatisfy { $0 == 0 })
        XCTAssertTrue(descending[roof].contains { $0 > 128 })
        XCTAssertTrue(seam.contains { unstable[$0] > 128 })
        let singles = [cue(8), dream, trembling, twisted, torn, descending, unstable]
        XCTAssertTrue(singles[0] != dream)
        XCTAssertTrue(trembling != dream)
        XCTAssertTrue(unstable != trembling)
        for (index, single) in singles.enumerated() {
            let columns = single.indices.filter { single[$0] > 128 }.map { $0 % context.width }
            XCTAssertFalse(columns.isEmpty)
            XCTAssertTrue(columns.allSatisfy { abs($0 - midX) < context.width * 47 / 100 })
            if index < 2 {
                // 「巨献」和「梦想」必须是占据大半画幅的特写，而非只加大背景留白。
                XCTAssertGreaterThan(try XCTUnwrap(columns.max()) - XCTUnwrap(columns.min()), context.width / 2)
            }
        }
        let contact = cue(Timing.impact)
        let cracked = cue(Timing.shatter - 1)
        let flying = cue(Timing.shatter + 3)
        let settled = cue(Timing.cleared)
        // 落稳后「破灭的」不再移动，原本实心的笔画逐渐裂开，三个字都有断口。
        let spreading = cue((Timing.cleared + Timing.cracksComplete) / 2)
        let crackedWord = cue(Timing.cracksComplete)
        let gaps = settled.indices.filter { settled[$0] > 230 && crackedWord[$0] < 40 }
        XCTAssertTrue(gaps.contains { spreading[$0] < 80 })
        XCTAssertTrue(gaps.contains { spreading[$0] > 200 })
        for x in [midX - 65, midX, midX + 65] {
            XCTAssertTrue(gaps.contains { abs($0 % context.width - x) < 30 })
        }
        XCTAssertFalse(Timing.needsFrame(at: Timing.title - 1))
        XCTAssertTrue(crackedWord == alpha(Timing.progress(at: Timing.title - 1), phase: .intro(intro)))
        // 单行片名入场先撕裂两拍，再反向叠回「破灭的」。脉冲归零后，只有裂痕继续颤动。
        let entering = cue(Timing.title + 4)
        let echo = cue(Timing.title + 8)
        XCTAssertTrue(echo.indices.contains { i in
            pixels[i * 4 + 1] > 32 && pixels[i * 4 + 1] > pixels[i * 4]
        })
        let recoil = cue(Timing.title + 12)
        let singleLine = cue(Timing.title + 28)
        XCTAssertTrue(echo != recoil && recoil != singleLine)
        // 转场在没有文字的两侧也可见，定格后两端只有原本的玻璃裂痕。
        for x in [0, context.width - 1] {
            let edge = stride(from: x, to: singleLine.count, by: context.width)
            XCTAssertTrue(edge.contains { singleLine[$0] == 0 && echo[$0] > 20 && recoil[$0] < 10 })
            XCTAssertTrue(edge.contains { singleLine[$0] == 0 && recoil[$0] > 15 && echo[$0] < 10 })
        }
        XCTAssertTrue(echo.indices.contains { i in
            // 第三拍实心笔画向左偏移 8 pt，透过新片名的笔画间隙闪现，随后消失。
            i % context.width < context.width / 2 - 80 && crackedWord[i + 8] > 235 &&
                entering[i] < 10 && echo[i] > 70 && echo[i] < 150 && singleLine[i] < 10
        })
        // 整框故障结束后，两端的裂口仍在各自颤动，不能只是整条线一起平移。
        let hold = stride(from: Timing.title + 28, to: Timing.assemble, by: 2)
        XCTAssertTrue(hold.allSatisfy { Timing.needsFrame(at: $0) })
        var leftRows = Set<Int>(), rightRows = Set<Int>(), slopes = Set<Int>()
        for tick in [Timing.title + 28, Timing.title + 30, Timing.title + 46, Timing.assemble - 2] {
            let frame = cue(tick)
            let leftRow = try XCTUnwrap((0..<context.height).first { frame[$0 * context.width] > 128 })
            let rightRow = try XCTUnwrap((0..<context.height).first { frame[($0 + 1) * context.width - 1] > 128 })
            leftRows.insert(leftRow)
            rightRows.insert(rightRow)
            slopes.insert(rightRow - leftRow)
            // 裂缝上方的笔画不随裂缝抖动。
            for y in 12..<30 {
                let start = y * context.width + context.width / 2 - 45
                XCTAssertTrue(frame[start..<(start + 90)] == singleLine[start..<(start + 90)])
            }
        }
        XCTAssertGreaterThan(leftRows.count, 1)
        XCTAssertGreaterThan(rightRows.count, 1)
        XCTAssertGreaterThan(slopes.count, 1)
        // 撞击瞬间裂痕才抵达两端。「梦想」先在下方断开，此时上方的「破灭的」仍完整。
        for x in [0, context.width - 1] {
            let edge = stride(from: x, to: contact.count, by: context.width)
            XCTAssertTrue(edge.contains { contact[$0] > 80 && settled[$0] > 100 })
        }
        let pinned = cue(Timing.impact + 4)
        for row in 0..<(context.height / 3) {
            let start = row * context.width + midX - 65
            let upper = start..<(start + 130)
            XCTAssertTrue(contact[upper] == pinned[upper])
        }
        // 玻璃的斜向分支仍可能穿过断口，只统计撞击前后消失的实心笔画。
        let connected = seam.filter { contact[$0] > 180 && settled[$0] < 32 }
        XCTAssertFalse(connected.isEmpty)
        XCTAssertGreaterThan(connected.filter { cracked[$0] < 60 }.count, connected.count / 2)
        // 隐去「梦想」做对照：飞出的必须是它的实际笔画，落稳后的「破灭的」不受影响。
        text.addAttribute(.foregroundColor, value: NSColor.clear, range: intro.words[1])
        let withoutDream = cue(Timing.shatter + 3)
        XCTAssertTrue(settled == cue(Timing.cleared))
        text.addAttribute(.foregroundColor, value: HelpShatterFrame.blood, range: intro.words[1])
        for side in [-1, 1] {
            XCTAssertTrue(flying.indices.contains { i in
                (i % context.width - context.width / 2) * side > 120 &&
                    flying[i] > 180 && withoutDream[i] < 120 && settled[i] < 10
            })
        }
        // 单行片名的首尾字应同时出现在中心两侧，避开中间裂口和边缘分叉。
        let midY = context.height / 2
        let outer = context.width * 3 / 8
        let inner = context.width / 4
        for columns in [(midX - outer)..<(midX - inner), (midX + inner)..<(midX + outer)] {
            for rows in [(midY - 44)..<(midY - 22), (midY + 22)..<(midY + 44)] {
                let count = rows.reduce(0) { sum, row in
                    sum + columns.filter { singleLine[row * context.width + $0] > 180 }.count
                }
                XCTAssertGreaterThan(count, 40)
            }
        }
        for x in [0, context.width - 1] {
            XCTAssertTrue((midY - 18...midY + 18).contains { singleLine[$0 * context.width + x] > 100 })
        }
        XCTAssertTrue(alpha(1, phase: .intro(intro)) == intact)
        // 撞击之前就有色差和错位，临界帧比刚入场时偏移更大。
        func difference(_ frame: [UInt8]) -> Int {
            zip(intact, frame).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        }
        XCTAssertLessThan(difference(alpha(0.99, phase: .intro(intro))),
                          difference(alpha(0.9, phase: .intro(intro))))
        let first = difference(alpha(1.0 / 18, phase: .tension))
        XCTAssertGreaterThan(first, 0)
        XCTAssertGreaterThan(difference(alpha(1, phase: .tension)), first)
        // 撞击后 100 ms，两端均应已有实体碎片飞出字形，而不只是半透明色影。
        let burst = alpha(0.1 / 1.8)
        let solid = intact.indices.filter { intact[$0] > 128 }.map { $0 % context.width }
        let left = try XCTUnwrap(solid.min())
        let right = try XCTUnwrap(solid.max())
        let fractured = alpha(0.26)
        let particles = alpha(0.46)
        let ink = intact.reduce(0) { $0 + Int($1) }
        XCTAssertGreaterThan(ink, 0)

        // 两次文字消失期间必须留下完全相同的一道红色裂口，贯穿面板而非只覆盖字宽。
        let scar = alpha(0.63)
        let redColumns = Set(scar.indices.compactMap { i -> Int? in
            let red = Int(pixels[i * 4])
            return red > 90 && red > Int(pixels[i * 4 + 1]) * 2 ? i % context.width : nil
        })
        XCTAssertEqual(redColumns.count, context.width)
        let covered = intact.indices.filter { intact[$0] > 128 && scar[$0] > 128 }
        XCTAssertLessThan(covered.count, solid.count / 2)
        XCTAssertTrue(alpha(0.84) == scar)
        // 排除静止裂痕本身，确认飞出的是真实碎片，粒子也在闪回之前消失。
        XCTAssertTrue(burst.indices.contains { $0 % context.width < left - 12 && burst[$0] > 128 && scar[$0] < 32 })
        XCTAssertTrue(burst.indices.contains { $0 % context.width > right + 12 && burst[$0] > 128 && scar[$0] < 32 })
        XCTAssertTrue(fractured.indices.contains { intact[$0] == 0 && scar[$0] < 32 && fractured[$0] > 128 })
        XCTAssertTrue(particles.indices.contains { scar[$0] == 0 && particles[$0] > 0 })
        let flash = alpha(0.72)
        let rebound = alpha(0.74)
        XCTAssertGreaterThan(flash.reduce(0) { $0 + Int($1) }, ink)
        XCTAssertTrue(flash.indices.contains { $0 % context.width < left - 12 && flash[$0] > 128 && scar[$0] < 32 })
        // 两次闪回都要给首尾字留出边距，只有裂痕能延伸至面板边缘。
        for x in [0, context.width - 1] {
            for i in stride(from: x, to: scar.count, by: context.width) {
                XCTAssertEqual(flash[i], scar[i])
                XCTAssertEqual(rebound[i], scar[i])
            }
        }
        XCTAssertLessThan(difference(alpha(0.98)), difference(flash))
        XCTAssertTrue(alpha(1) == intact)

        // 有分词的标题不重聚，闪回双行后由下到上消融，末尾只剩气泡和涟漪。
        func finale(_ seconds: CGFloat) -> [UInt8] {
            alpha(seconds * 30 / CGFloat(HelpShatterFrame.DissolveTiming.total), phase: .dissolve(intro))
        }
        let frozen = finale(0)
        XCTAssertTrue(frozen == finale(0.35))
        let half = finale(1.54)
        let top = 0..<(context.width * context.height * 2 / 5)
        let bottom = (context.width * context.height * 3 / 5)..<frozen.count
        func solidCount(_ frame: [UInt8], in area: Range<Int>) -> Int {
            area.filter { frame[$0] > 180 }.count
        }
        XCTAssertGreaterThan(solidCount(half, in: top), 500)
        XCTAssertLessThan(solidCount(half, in: bottom), solidCount(frozen, in: bottom) / 3)
        let current = finale(1.38)
        XCTAssertTrue(bottom.contains { current[$0] > 100 && frozen[$0] == 0 })
        let radical = finale(2.45)
        let bubbles = finale(2.8)
        XCTAssertGreaterThan(solidCount(radical, in: top), 30)
        XCTAssertLessThan(solidCount(radical, in: top), solidCount(half, in: top) / 3)
        // 排除顶端的水面高光，亮笔画应聚在「泡」字左侧；气泡沿原位置升起。
        let above = (context.width * 10)..<(context.width * context.height / 2)
        let dots = above.filter { radical[$0] > 180 }
        XCTAssertFalse(dots.isEmpty)
        XCTAssertTrue(dots.allSatisfy { $0 % context.width < context.width / 2 - 30 })
        XCTAssertTrue(above.contains { bubbles[$0] > 100 && radical[$0] < 80 })
        let ripple = finale(3.62)
        XCTAssertTrue(top.contains { ripple[$0] > 15 })
        XCTAssertTrue(bottom.allSatisfy { ripple[$0] == 0 })
        XCTAssertTrue(alpha(1, phase: .dissolve(intro)).allSatisfy { $0 == 0 })
        XCTAssertTrue(alpha(0, phase: .blackout).allSatisfy { $0 == 0 })
        XCTAssertEqual(text.string, title)
        XCTAssertEqual(layout.usedRect(for: container), bounds)
    }

    func testShatterIntroFollowsTheCueOrderWithoutChangingTheTitle() throws {
        let blocks = HelpMarkdownParser.parse("""
        <!-- shatter: Presenting | Dreams | Shatter | Mirage | City -->
        Presenting: Mirage City, Where Dreams Shatter
        <!-- shatter: 巨献 | 梦想 | 破灭的 | 泡影 | 之城 -->
        巨献梦想破灭的泡影之城
        <!-- shatter: Представляем | мечты | разбиваются | город | мираж -->
        Представляем город-мираж, где разбиваются мечты
        <!-- shatter: 巨献 | 梦想 | 破灭 | 泡影 | 泡影之城 -->
        巨献梦想破灭的泡影之城
        <!-- shatter -->
        旧版片名
        """)
        XCTAssertEqual(blocks.count, 5)
        let cases = [
            (["Presenting", "Dreams", "Shatter", "Mirage", "City"], "Mirage City"),
            (["巨献", "梦想", "破灭的", "泡影", "之城"], "泡影之城"),
            (["Представляем", "мечты", "разбиваются", "город", "мираж"], "город-мираж")
        ]
        for (block, (words, name)) in zip(blocks, cases) {
            guard case let .paragraph(title) = block.content else { return XCTFail("Missing title") }
            let intro = try XCTUnwrap(block.shatterIntro)
            XCTAssertEqual(intro.words.map { (title as NSString).substring(with: $0) }, words)
            XCTAssertEqual(intro.cues.map { (title as NSString).substring(with: $0) }, Array(words.prefix(3)) + [name])
        }
        for block in blocks.suffix(2) {
            XCTAssertNil(block.shatterIntro)
            XCTAssertEqual(block.paragraphEffect, .shatter)
        }
    }

    func testGlitchHeadingUsesVisibleTextAndKeepsAnchorAndOutlineTitle() throws {
        let blocks = HelpMarkdownParser.parse("""
        ### 🚨 **故障** 标题 <!-- toc: 短标题 -->
        <!-- glitch-heading: 故障 -->
        ### 下一节
        <!-- glitch-heading: 不存在 -->
        """)
        XCTAssertEqual(blocks.count, 2)
        let heading = try XCTUnwrap(blocks.first)
        XCTAssertEqual(heading.headingEffect?.glitch, ("🚨 故障 标题" as NSString).range(of: "故障"))
        XCTAssertNil(heading.headingEffect?.collapse)
        XCTAssertEqual(heading.outlineTitle, "短标题")
        XCTAssertEqual(HelpHeadingAnchors(blocks: blocks)[heading.id], "#故障-标题")
        XCTAssertNil(blocks.last?.headingEffect)
        let overlap = try XCTUnwrap(HelpHeadingEffect(title: "功绩社会", targets: "功绩; collapse: 功绩社会"))
        XCTAssertNil(overlap.collapse)
        let heartbeat = try XCTUnwrap(HelpHeadingEffect(
            title: "功绩社会的赛博精神病",
            targets: "赛博精神病; collapse: 功绩社会; heartbeat: 的"
        ))
        XCTAssertEqual(heartbeat.heartbeat, ("功绩社会的赛博精神病" as NSString).range(of: "的"))
        let overlappingHeartbeat = try XCTUnwrap(HelpHeadingEffect(
            title: "功绩社会的赛博精神病",
            targets: "赛博精神病; heartbeat: 赛博精神病"
        ))
        XCTAssertNil(overlappingHeartbeat.heartbeat)
    }

    func testHeadingHeartbeatSkipsMatchingLettersInsideKeywords() throws {
        for title in ["Burning in the City", "City in the Burning"] {
            let effect = try XCTUnwrap(HelpHeadingEffect(title: title, targets: "Burning; collapse: City; heartbeat: in"))
            let connector = (title as NSString).range(of: " in ")
            XCTAssertEqual(effect.heartbeat, NSRange(location: connector.location + 1, length: 2), title)
        }
    }

    func testGlitchHeadingTearsInOppositeDirectionsThenRecoilsAndRecovers() throws {
        let range = NSRange(location: 0, length: 4)
        let bounds = CGRect(x: 0, y: 0, width: 80, height: 25)
        let start = try XCTUnwrap(HelpHeadingTear(range: range, step: 0))
        let split = try XCTUnwrap(HelpHeadingTear(range: range, step: HelpHeadingTear.leadSteps - 1))
        let upper = split.offset(upper: true, in: bounds)
        let lower = split.offset(upper: false, in: bounds)
        XCTAssertLessThan(upper.x, start.offset(upper: true, in: bounds).x)
        XCTAssertGreaterThan(lower.x - upper.x, 8)
        XCTAssertGreaterThan(lower.y - upper.y, 3)
        XCTAssertEqual(upper, CGPoint(x: -lower.x, y: -lower.y))

        let recoil = try XCTUnwrap(HelpHeadingTear(range: range, step: 5))
        let rebound = recoil.offset(upper: true, in: bounds)
        XCTAssertGreaterThan(rebound.x, 0)
        XCTAssertLessThan(rebound.x, abs(upper.x))
        XCTAssertLessThan(rebound.y, 0)
        XCTAssertNil(HelpHeadingTear(range: range, step: 9))
    }

    func testGlitchTypingKeepsPausesWithinReadingBudget() {
        XCTAssertTrue(HelpGlitchTyping.cadence(length: 0).isEmpty)
        for length in [1, 8, 12, 32, 80] {
            let steps = HelpGlitchTyping.cadence(length: length)
            var frame = HelpGlitchTyping.Frame()
            var time = 0
            var pausedMidLine = false
            for step in steps {
                XCTAssertGreaterThan(step.untilMS, time)
                XCTAssertGreaterThanOrEqual(step.visible, frame.offsets.count)
                if step.visible == frame.offsets.count && step.visible < length { pausedMidLine = true }
                frame.advance(to: step.visible)
                time = step.untilMS
            }
            if length > 5 { XCTAssertTrue(pausedMidLine) }
            XCTAssertEqual(frame.offsets.count, length)
            XCTAssertLessThanOrEqual(time, HelpGlitchTyping.maxTypingMS)
            let typed = Duration.milliseconds(HelpGlitchTyping.rightDelayMS + time)
            XCTAssertGreaterThanOrEqual(HelpGlitchPlayback.interval - typed, .milliseconds(800))
            for _ in 0..<4 { frame.advance(to: length) }
            XCTAssertTrue(frame.offsets.allSatisfy { $0 == .zero })
        }
    }

    func testGlitchPlaybackCompletesTenBeatsInEighteenSeconds() {
        let start = ContinuousClock.now
        var playback = HelpGlitchPlayback()
        playback.setSuspended(false, at: start)
        XCTAssertLessThan(HelpGlitchTyping.leftDelayMS, HelpGlitchTyping.rightDelayMS)
        for beat in 1...10 {
            let next = start + .milliseconds(1800 * beat)
            XCTAssertEqual(playback.deadline, next)
            playback.update(at: next)
            XCTAssertEqual(playback.beat, beat)
        }
    }

    func testGlitchPlaybackCapsRepeatedHoverAndContinuesUnderStationaryPointer() {
        let start = ContinuousClock.now
        var playback = HelpGlitchPlayback()
        playback.setSuspended(false, at: start)
        playback.setHovering(true, at: start + .milliseconds(1200))
        playback.setHovering(false, at: start + .milliseconds(1400))
        XCTAssertEqual(playback.deadline, start + .seconds(2))

        playback.setHovering(true, at: start + .milliseconds(1500))
        XCTAssertTrue(playback.holding)
        XCTAssertEqual(playback.deadline, start + .milliseconds(1900))
        playback.update(at: start + .milliseconds(1900))
        XCTAssertFalse(playback.holding)
        XCTAssertEqual(playback.deadline, start + .milliseconds(2400))
        playback.update(at: start + .milliseconds(2400))
        XCTAssertEqual(playback.beat, 1)
        XCTAssertFalse(playback.holding)
        XCTAssertEqual(playback.deadline, start + .milliseconds(4200))
    }

    func testGlitchPlaybackResumesRemainderAfterSearchOrInactivity() {
        let start = ContinuousClock.now
        var playback = HelpGlitchPlayback()
        playback.setSuspended(false, at: start)
        playback.setSuspended(true, at: start + .milliseconds(1500))
        XCTAssertNil(playback.deadline)
        playback.setSuspended(false, at: start + .seconds(10))
        XCTAssertEqual(playback.beat, 0)
        XCTAssertEqual(playback.deadline, start + .milliseconds(10300))
    }
}
