import Foundation
import XCTest
@testable import Nigate

extension HelpMarkdownParserTests {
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
