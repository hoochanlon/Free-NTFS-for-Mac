import AppKit
import XCTest
@testable import Nigate

final class TrayMixedActivityTests: XCTestCase {
    func testMixedLensRequiresBothActivitiesAndEnabledIndicator() {
        let mixed = DeviceFleetStatus.Activity(transferring: 1, deleting: 1)
        XCTAssertTrue(TrayStatusDotBlink.isMixed(activity: .deleting, counts: mixed))
        XCTAssertTrue(TrayStatusDotBlink.isMixed(activity: .writing, counts: mixed))
        XCTAssertFalse(TrayStatusDotBlink.isMixed(activity: .idle, counts: mixed))
        XCTAssertFalse(TrayStatusDotBlink.isMixed(activity: .deleting, counts: .init(transferring: 0, deleting: 2)))
        XCTAssertFalse(TrayStatusDotBlink.isMixed(activity: .writing, counts: .init(transferring: 2, deleting: 0)))
        XCTAssertFalse(TrayStatusDotBlink.isMixed(activity: .deleting, counts: nil))
    }

    func testMixedLensRetainsBlinkTimingAndDarkensBothColors() {
        XCTAssertTrue(TrayStatusDotBlink.isLit(active: true, tick: 0))
        XCTAssertFalse(TrayStatusDotBlink.isLit(active: true, tick: 1))
        for color in [NSColor.systemGreen, .systemRed] {
            XCTAssertEqual(TrayStatusDotBlink.lensColor(color, lit: true), color)
            XCTAssertNotEqual(TrayStatusDotBlink.lensColor(color, lit: false), color)
        }
    }
}
