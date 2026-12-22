import SwiftUI
import XCTest
@testable import Nigate

final class TrayPanelPlacementTests: XCTestCase {
    private let visible = CGRect(x: 0, y: 0, width: 1440, height: 878)
    private let size = CGSize(width: TrayLayout.width, height: 320)

    func testDefaultTraySizeGrowsAndWidensForAlphabeticLanguages() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        L10n.apply(.zhCN)
        XCTAssertEqual(TrayLayout.width, 460)
        XCTAssertEqual(TrayLayout.defaultListHeight, 2 * 144 + 10)
        XCTAssertEqual(TrayLayout.emptyListHeight, 176)
        L10n.apply(.en)
        XCTAssertEqual(TrayLayout.width, 520)
        L10n.apply(.de)
        XCTAssertEqual(TrayLayout.width, 520)
        L10n.apply(.ja)
        XCTAssertEqual(TrayLayout.width, 460)
    }

    func testEstimatedHeightGrowsWithDevices() {
        let one = TrayLayout.estimatedHeight(deviceCount: 1)
        let two = TrayLayout.estimatedHeight(deviceCount: 2)
        XCTAssertEqual(two - one, TrayLayout.cardHeight + TrayLayout.cardGap, accuracy: 0.5)
        XCTAssertEqual(two, TrayLayout.estimatedHeight(deviceCount: 4), accuracy: 0.5)
        XCTAssertEqual(
            TrayLayout.estimatedHeight(deviceCount: 4),
            TrayLayout.estimatedHeight(deviceCount: 6),
            accuracy: 0.5
        )
    }

    @MainActor
    func testOperationRingMovesAroundTrayLogoAndRestoresIdleImage() async throws {
        _ = NSApplication.shared
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let model = AppModel(settings: AppSettings(), saveSettings: { _ in })
        let device = NTFSDevice(
            disk: "disk6s1", devicePath: "/dev/disk6s1", volume: "/Volumes/Test", volumeName: "Test",
            volumeUuid: nil, isReadOnly: false, options: "", isMounted: true,
            isUnmounted: false, canFormat: false, capacity: nil
        )
        model.devices = [device]
        model.settings.trayOperationRing = true
        let tray = TrayController()
        defer { tray.tearDown() }
        tray.attach(model)
        let button = try XCTUnwrap(tray.item?.button)
        let original = try XCTUnwrap(button.image)
        XCTAssertEqual(original.size, CGSize(width: 22, height: 22))
        // 用空闲图标的白点实测圆心；只取孔内的像素，排除白色外壳。
        func whiteCenter(in image: NSImage, near point: CGPoint? = nil) throws -> CGPoint {
            let data = try XCTUnwrap(image.tiffRepresentation)
            let bitmap = try XCTUnwrap(NSBitmapImageRep(data: data))
            let pixel = image.size.width / CGFloat(bitmap.pixelsWide)
            var weight: CGFloat = 0
            var sum = CGPoint.zero
            for y in 0..<bitmap.pixelsHigh {
                for x in 0..<bitmap.pixelsWide {
                    let px = (CGFloat(x) + 0.5) * pixel
                    let py = image.size.height - (CGFloat(y) + 0.5) * pixel
                    if let point, hypot(px - point.x, py - point.y) >= 2 { continue }
                    guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                    let white = min(color.redComponent, color.greenComponent, color.blueComponent) * color.alphaComponent
                    weight += white
                    sum.x += px * white
                    sum.y += py * white
                }
            }
            XCTAssertGreaterThan(weight, 0)
            return CGPoint(x: sum.x / weight, y: sum.y / weight)
        }
        let center = try whiteCenter(in: original, near: CGPoint(x: 7, y: 7))

        // 位图从左上角取样，进度弧在左下原点的画布中绘制。
        func ringPixels(in frame: NSImage? = nil, where matches: (NSColor) -> Bool) throws -> Set<Int> {
            let image = try XCTUnwrap(frame ?? button.image)
            XCTAssertEqual(image.size, original.size)
            let data = try XCTUnwrap(image.tiffRepresentation)
            let bitmap = try XCTUnwrap(NSBitmapImageRep(data: data))
            let scale = CGFloat(bitmap.pixelsWide) / image.size.width
            var result = Set<Int>()
            for y in 0..<bitmap.pixelsHigh {
                for x in 0..<bitmap.pixelsWide {
                    let dx = (CGFloat(x) + 0.5) / scale - center.x
                    let dy = image.size.height - (CGFloat(y) + 0.5) / scale - center.y
                    guard (2.4...5.6).contains(hypot(dx, dy)),
                          let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                          color.alphaComponent > 0.7 else { continue }
                    if matches(color) { result.insert(y * bitmap.pixelsWide + x) }
                }
            }
            return result
        }

        func ringPixels(matching target: NSColor, in frame: NSImage? = nil) throws -> Set<Int> {
            let expected = try XCTUnwrap(target.usingColorSpace(.sRGB))
            return try ringPixels(in: frame) { color in
                max(abs(color.redComponent - expected.redComponent),
                    abs(color.greenComponent - expected.greenComponent),
                    abs(color.blueComponent - expected.blueComponent)) < 0.12
            }
        }

        func hueCount(in frame: NSImage? = nil) throws -> Int {
            var hues = Set<Int>()
            _ = try ringPixels(in: frame) { color in
                if color.saturationComponent > 0.65 {
                    hues.insert(Int(color.hueComponent * 6) % 6)
                }
                return false
            }
            return hues.count
        }

        func assertSingleColor(_ color: NSColor, in frame: NSImage? = nil, line: UInt = #line) throws {
            XCTAssertFalse(try ringPixels(matching: color, in: frame).isEmpty, line: line)
            XCTAssertLessThan(try hueCount(in: frame), 6, line: line)
        }

        let readOnly = NSColor(Palette.warning)
        let format = NSColor(srgbRed: 0, green: 120.0 / 255, blue: 212.0 / 255, alpha: 1)
        let confirm = try XCTUnwrap(WindowConfirm(deviceAction: .format, on: device, devices: [device]) {
            XCTFail("不应执行格式化")
        })
        // 弹窗不必等 500 ms，也不依赖底部进度文字。
        model.windowConfirm = confirm
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertNil(model.progressHint)
        XCTAssertNil(model.bottomProgress.publishedKind)
        try assertSingleColor(format)
        model.settings.trayOperationRing = false
        tray.reload()
        XCTAssertTrue(button.image === original)
        model.settings.trayOperationRing = true
        tray.reload()
        try assertSingleColor(format)
        model.cancelWindowConfirm()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(button.image === original)

        // 两个同类任务共用一种进度环样式；第二个任务结束后第一个仍在进行。
        let first = UUID(), second = UUID()
        for action in [DeviceAction.eject, .repair, .rename] {
            model.beginInteractiveAction(action, owner: first)
            model.beginInteractiveAction(action, owner: second)
            try await Task.sleep(for: .milliseconds(100))
            if action == .eject {
                // 光碟反光同时包含青绿、银蓝和淡紫，但不是多操作的高饱和彩虹。
                for tint in [NSColor(srgbRed: 0.50, green: 0.90, blue: 0.84, alpha: 1),
                             NSColor(srgbRed: 0.57, green: 0.74, blue: 0.95, alpha: 1),
                             NSColor(srgbRed: 0.78, green: 0.65, blue: 0.98, alpha: 1)] {
                    XCTAssertFalse(try ringPixels(matching: tint).isEmpty, "缺少光碟反光色：\(tint)")
                }
                XCTAssertLessThan(try hueCount(), 6)
            } else {
                try assertSingleColor(TrayOperationArtwork.color(for: action))
            }
            model.endInteractiveAction(owner: second)
            model.endInteractiveAction(owner: first)
        }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(button.image === original)

        // 没有弹窗的短任务仍要避免闪烁。
        model.beginProgress(.restore, for: [device])
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(try ringPixels(matching: readOnly).isEmpty)
        XCTAssertEqual(model.bottomProgress.publishedKind, .restoreReadOnly(names: [device.volumeName]))
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        var frames = Set<Set<Int>>()
        for _ in 0..<40 {
            try await Task.sleep(for: .milliseconds(50))
            let pixels = try ringPixels(matching: readOnly)
            if !pixels.isEmpty { frames.insert(pixels) }
            if frames.count >= (reduced ? 1 : 3) { break }
        }
        XCTAssertEqual(frames.count, reduced ? 1 : 3)

        // 确认框与后台任务并存时显示彩虹环，不改变底部进度。
        let restoreHint = try XCTUnwrap(model.progressHint)
        model.windowConfirm = confirm
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(try hueCount(), 6)
        XCTAssertEqual(model.progressHint, restoreHint)
        model.cancelWindowConfirm()
        try await Task.sleep(for: .milliseconds(100))
        try assertSingleColor(readOnly)
        XCTAssertEqual(model.progressHint, restoreHint)

        // 两种后台操作即使只发布一条提示，也要显示完整彩虹环。
        model.beginProgress(.format, for: [device])
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(try hueCount(), 6)

        let kind = try XCTUnwrap(model.bottomProgress.publishedKind)
        let hint = try XCTUnwrap(model.progressHint)
        model.settings.trayOperationRing = false
        tray.reload()
        XCTAssertTrue(button.image === original)
        XCTAssertEqual(model.bottomProgress.publishedKind, kind)
        XCTAssertEqual(model.progressHint, hint)
        model.settings.trayOperationRing = true
        tray.reload()
        XCTAssertEqual(try hueCount(), 6)
        let failed = TrayOperationArtwork.image(over: original, angle: 0, actions: [.format, .restore], failed: true)
        try assertSingleColor(.systemRed, in: failed)

        // 透明底上的蓝弧只有亮端含白色；相隔半圈的两个亮端，其中点应落在图标白点上。
        let blank = NSImage(size: original.size, flipped: false) { _ in true }
        func tip(at angle: CGFloat) throws -> CGPoint {
            let frame = TrayOperationArtwork.image(over: blank, angle: angle, actions: [.format], failed: false)
            return try whiteCenter(in: frame)
        }
        for angle in stride(from: CGFloat.zero, to: 180, by: 22.5) {
            let a = try tip(at: angle)
            let b = try tip(at: angle + 180)
            XCTAssertEqual((a.x + b.x) / 2, center.x, accuracy: 0.15, "\(angle)°")
            XCTAssertEqual((a.y + b.y) / 2, center.y, accuracy: 0.15, "\(angle)°")
        }

        model.endProgress(.format, for: device)
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(model.bottomProgress.publishedKind, .restoreReadOnly(names: [device.volumeName]))
        try assertSingleColor(readOnly)
        model.endProgress(.restore, for: device)
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertTrue(try ringPixels(matching: readOnly).isEmpty)
        XCTAssertTrue(button.image === original)
    }

    @MainActor
    func testOperationRingColors() throws {
        let cases: [(DeviceAction, Color)] = [
            (.restore, Palette.warning), (.mount, Palette.success), (.unmount, FleetStatusDot.unmounted),
            (.eject, Color(.sRGB, red: 0.57, green: 0.74, blue: 0.95)),
            (.repair, Color(.sRGB, red: 1, green: 0.85, blue: 0.08)),
            (.rename, Color(.sRGB, red: 0.65, green: 0.35, blue: 1))
        ]
        for (kind, badge) in cases {
            let expected = try XCTUnwrap(NSColor(badge).usingColorSpace(.sRGB))
            let actual = try XCTUnwrap(TrayOperationArtwork.color(for: kind).usingColorSpace(.sRGB))
            XCTAssertEqual(actual.redComponent, expected.redComponent, accuracy: 1.0 / 255)
            XCTAssertEqual(actual.greenComponent, expected.greenComponent, accuracy: 1.0 / 255)
            XCTAssertEqual(actual.blueComponent, expected.blueComponent, accuracy: 1.0 / 255)
            XCTAssertEqual(actual.alphaComponent, expected.alphaComponent, accuracy: 1.0 / 255)
        }
    }

    func testEstimatedHeightUsesPreferredListHeight() {
        let list = TrayLayout.maxListHeight
        let two = TrayLayout.estimatedHeight(deviceCount: 4)
        let stretched = TrayLayout.estimatedHeight(deviceCount: 4, listHeight: list)
        XCTAssertEqual(stretched - two, list - TrayLayout.defaultListHeight, accuracy: 0.5)
    }

    func testFourOrMoreDevicesScrollInsteadOfGrowing() {
        XCTAssertFalse(TrayLayout.needsScroll(1))
        XCTAssertFalse(TrayLayout.needsScroll(2))
        XCTAssertTrue(TrayLayout.needsScroll(3))
        XCTAssertTrue(TrayLayout.needsScroll(4))
        XCTAssertEqual(TrayLayout.listHeight(deviceCount: 4), TrayLayout.defaultListHeight, accuracy: 0.5)
        XCTAssertEqual(TrayLayout.listHeight(deviceCount: 2), TrayLayout.defaultListHeight, accuracy: 0.5)
        XCTAssertLessThan(TrayLayout.listHeight(deviceCount: 1), TrayLayout.defaultListHeight)
    }

    func testBottomDragCapsAtMainWindowHeight() {
        let two = TrayListResize.minListHeight(deviceCount: 6)
        let stretched = TrayListResize.maxListHeight(deviceCount: 6)
        XCTAssertEqual(TrayLayout.maxPanelHeight, WindowLayout.minHeight)
        XCTAssertEqual(two, TrayLayout.defaultListHeight, accuracy: 0.5)
        XCTAssertEqual(stretched, TrayLayout.maxListHeight, accuracy: 0.5)
        XCTAssertEqual(
            TrayLayout.estimatedHeight(deviceCount: 6, listHeight: stretched),
            WindowLayout.minHeight,
            accuracy: 0.5
        )
        XCTAssertEqual(TrayListResize.clamp(0, deviceCount: 6), two, accuracy: 0.5)
        XCTAssertEqual(TrayListResize.clamp(10_000, deviceCount: 6), stretched, accuracy: 0.5)
        XCTAssertFalse(TrayListResize.canResize(deviceCount: 0))
        XCTAssertFalse(TrayListResize.canResize(deviceCount: 1))
        XCTAssertFalse(TrayListResize.canResize(deviceCount: 2))
        XCTAssertTrue(TrayListResize.canResize(deviceCount: 3))
        XCTAssertTrue(TrayListResize.canResize(deviceCount: 4))
        XCTAssertEqual(
            TrayListResize.maxListHeight(deviceCount: 3),
            TrayLayout.contentListHeight(3),
            accuracy: 0.5
        )
        XCTAssertLessThan(TrayListResize.maxListHeight(deviceCount: 3), stretched)
    }

    func testMaxStretchStopsAtMeasuredCards() {
        let measured: CGFloat = 400
        XCTAssertEqual(
            TrayListResize.maxListHeight(deviceCount: 4, contentHeight: measured),
            measured,
            accuracy: 0.5
        )
        XCTAssertEqual(
            TrayListResize.clamp(10_000, deviceCount: 4, contentHeight: measured),
            measured,
            accuracy: 0.5
        )
        let card = (measured - 3 * TrayLayout.cardGap) / 4
        XCTAssertEqual(
            TrayListResize.minListHeight(deviceCount: 4, contentHeight: measured),
            2 * card + TrayLayout.cardGap,
            accuracy: 0.5
        )
        XCTAssertLessThan(
            TrayListResize.maxListHeight(deviceCount: 6, contentHeight: 600),
            600
        )
    }

    @MainActor
    func testRepeatedMeasurementsRestoreDraggedHeightWithoutIntermediateEstimates() async {
        let metrics = TrayMetrics()
        metrics.preferredListHeight = 420
        let expanded = TrayListMeasurement(deviceCount: 4, height: 460)
        let collapsed = TrayListMeasurement(deviceCount: 3, height: 315)
        metrics.apply(expanded)
        XCTAssertEqual(metrics.listHeight, 420, accuracy: 0.5)
        for _ in 0..<5 {
            metrics.apply(collapsed)
            XCTAssertEqual(metrics.listHeight, 315, accuracy: 0.5)
            metrics.apply(expanded)
            XCTAssertEqual(metrics.listHeight, 420, accuracy: 0.5)
        }
        // 总高度相同也可能是不同的卡片数，不能跳过重新计算。
        metrics.apply(TrayListMeasurement(deviceCount: 2, height: 460))
        XCTAssertEqual(metrics.listHeight, 460, accuracy: 0.5)
    }

    func testRestoredListHeightKeepsPreferredStretch() {
        let preferred = TrayLayout.maxListHeight
        XCTAssertEqual(
            TrayListResize.restoredListHeight(preferred: preferred, deviceCount: 6),
            preferred,
            accuracy: 0.5
        )
        XCTAssertEqual(
            TrayListResize.restoredListHeight(preferred: nil, deviceCount: 6),
            TrayLayout.defaultListHeight,
            accuracy: 0.5
        )
        XCTAssertEqual(
            TrayListResize.restoredListHeight(preferred: preferred, deviceCount: 3),
            TrayListResize.maxListHeight(deviceCount: 3),
            accuracy: 0.5
        )
        XCTAssertEqual(
            TrayListResize.restoredListHeight(preferred: preferred, deviceCount: 1),
            TrayListResize.minListHeight(deviceCount: 1),
            accuracy: 0.5
        )
    }

    func testTrayListHeightSettingRoundTrip() throws {
        var settings = AppSettings()
        settings.trayListHeight = Double(TrayLayout.maxListHeight)
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.trayListHeight, Double(TrayLayout.maxListHeight))
        let fresh = try JSONDecoder().decode(AppSettings.self, from: try JSONEncoder().encode(AppSettings()))
        XCTAssertNil(fresh.trayListHeight)
    }

    func testCentersUnderStatusItemWhenItFits() {
        let button = CGRect(x: 700, y: 878, width: 22, height: 22)
        let origin = TrayPanelPlacement.origin(button: button, size: size, visible: visible)
        XCTAssertEqual(origin.x + size.width / 2, button.midX, accuracy: 0.5)
        XCTAssertEqual(origin.y + size.height, button.minY - TrayPanelPlacement.gap, accuracy: 0.5)
    }

    func testTopEdgeStaysGluedWhenHeightChanges() {
        let button = CGRect(x: 700, y: 878, width: 22, height: 22)
        let short = TrayPanelPlacement.origin(
            button: button,
            size: CGSize(width: TrayLayout.width, height: 200),
            visible: visible
        )
        let tall = TrayPanelPlacement.origin(
            button: button,
            size: CGSize(width: TrayLayout.width, height: 500),
            visible: visible
        )
        let expectedTop = button.minY - TrayPanelPlacement.gap
        XCTAssertEqual(short.y + 200, expectedTop, accuracy: 0.5)
        XCTAssertEqual(tall.y + 500, expectedTop, accuracy: 0.5)
    }

    func testAttachesToVisibleTopWhenButtonSitsInsideMenuBar() {
        let button = CGRect(x: 700, y: 880, width: 22, height: 22)
        let origin = TrayPanelPlacement.origin(button: button, size: size, visible: visible)
        XCTAssertEqual(origin.y + size.height, visible.maxY - TrayPanelPlacement.gap, accuracy: 0.5)
    }

    func testNearRightEdgeIsClamped() {
        let button = CGRect(x: 1420, y: 878, width: 22, height: 22)
        let origin = TrayPanelPlacement.origin(button: button, size: size, visible: visible)
        XCTAssertLessThan(origin.x + size.width / 2, button.midX)
        XCTAssertGreaterThanOrEqual(origin.x, visible.minX + TrayPanelPlacement.screenPad)
        XCTAssertLessThanOrEqual(origin.x + size.width, visible.maxX - TrayPanelPlacement.screenPad)
    }

    func testNearLeftEdgeIsClamped() {
        let button = CGRect(x: 8, y: 878, width: 22, height: 22)
        let origin = TrayPanelPlacement.origin(button: button, size: size, visible: visible)
        XCTAssertGreaterThan(origin.x + size.width / 2, button.midX)
        XCTAssertGreaterThanOrEqual(origin.x, visible.minX + TrayPanelPlacement.screenPad)
    }

    func testTallPanelDoesNotGoBelowVisibleArea() {
        let button = CGRect(x: 200, y: 200, width: 22, height: 22)
        let tall = CGSize(width: TrayLayout.width, height: 500)
        let origin = TrayPanelPlacement.origin(button: button, size: tall, visible: visible)
        XCTAssertGreaterThanOrEqual(origin.y, visible.minY + TrayPanelPlacement.screenPad)
    }
}
