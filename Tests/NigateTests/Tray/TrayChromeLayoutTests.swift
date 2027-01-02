import AVFoundation
import SwiftUI
import XCTest
@testable import Nigate

final class TrayChromeLayoutTests: XCTestCase {
    @MainActor
    func testBatchButtonsFitOneLineInEveryLanguage() async {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let model = AppModel()
        let volumes = (1...3).map { index in
            let disk = "disk6s\(index)"
            return NTFSDevice(
                disk: disk, devicePath: "/dev/\(disk)", volume: "/Volumes/\(disk)", volumeName: disk,
                volumeUuid: nil, isReadOnly: index == 1, options: "", isMounted: index != 3,
                isUnmounted: index == 3, canFormat: false, capacity: nil
            )
        }
        // 只读与可写卷共存时有五个按钮；再加未挂载卷时六个按钮全部出现。
        for count in [2, 3] {
            model.devices = Array(volumes.prefix(count))
            for language in AppLanguage.allCases where language != .system {
                L10n.apply(language)
                let context = "\(language), \(count) volumes"
                let available = TrayLayout.width - 2 * 18
                let actions = DeviceBatchActions(compact: true) {}.environmentObject(model)
                let host = NSHostingController(rootView: actions)
                let single = host.sizeThatFits(in: CGSize(width: 1200, height: 120))
                let tray = host.sizeThatFits(in: CGSize(width: available, height: 120))
                XCTAssertLessThanOrEqual(tray.width, available, context)
                XCTAssertEqual(tray.height, single.height, accuracy: 1, context)

                let header = NSHostingController(rootView: DevicePaneHeader {}.environmentObject(model))
                let wide = header.sizeThatFits(in: CGSize(width: 1200, height: 120))
                let window = header.sizeThatFits(in: CGSize(width: WindowLayout.width - 36, height: 120))
                XCTAssertLessThanOrEqual(window.width, WindowLayout.width - 36, context)
                // 主窗口空间不足时会从大号按钮切到常规尺寸，但不应增加第二行。
                XCTAssertLessThanOrEqual(window.height, wide.height + 1, context)
            }
        }
    }

    @MainActor
    func testTrayOpeningHeightFollowsLanguageAndKeepsPreferredListHeight() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let model = AppModel()
        model.settings.trayListHeight = nil
        let volumes = (4...7).map { index in
            let disk = "disk\(index)s1"
            return NTFSDevice(
                disk: disk, devicePath: "/dev/\(disk)", volume: "/Volumes/\(disk)", volumeName: disk,
                volumeUuid: nil, isReadOnly: index == 4, options: "", isMounted: true,
                isUnmounted: false, canFormat: false, capacity: Capacity(total: 100, used: 30, available: 70)
            )
        }
        model.devices = Array(volumes.prefix(2))
        let metrics = TrayMetrics()
        let panel = NSHostingView(rootView: TrayPopoverRoot(model: model, metrics: metrics) { _ in })

        // 复用同一面板，首帧就应匹配当前语言，而不是上一次打开的尺寸。
        func open(_ language: AppLanguage) -> CGFloat {
            L10n.apply(language)
            model.settings.language = language
            model.updateStatus()
            let size = panel.prepareForTrayDisplay()
            let content = TrayPopoverView().environmentObject(model).environmentObject(metrics)
            let ideal = NSHostingView(rootView: content).fittingSize
            XCTAssertEqual(size.width, TrayLayout.width, accuracy: 0.5, "\(language)")
            XCTAssertEqual(size.height, ideal.height, accuracy: 1, "\(language)")
            return size.height
        }

        let compact = open(.zhCN)
        let languages = AppLanguage.allCases.filter { $0 != .system }
        for language in languages {
            _ = open(language)
            // 各语言的面板总高度可以不同，但默认视口应完整容纳这两张卡片。
            let expected = metrics.contentHeight > 1 ? metrics.contentHeight : TrayLayout.defaultListHeight
            XCTAssertEqual(metrics.listHeight, expected, accuracy: 0.5, "\(language)")
        }
        XCTAssertEqual(open(.zhCN), compact, accuracy: 0.5)

        model.devices = volumes
        let preferred = TrayLayout.listHeight(deviceCount: 3, limit: 3)
        model.settings.trayListHeight = Double(preferred)
        metrics.preferredListHeight = preferred
        for language in languages {
            _ = open(language)
            XCTAssertEqual(metrics.listHeight, preferred, accuracy: 0.5, "\(language)")
        }
    }

    func testBatchRowsBalanceFiveButtonsAndPreserveOrder() {
        let sizes = [65, 110, 120, 75, 70].map { CGSize(width: $0, height: 20) }
        let rows = TrayBatchLayout().rows(for: sizes, width: 384)
        XCTAssertEqual(rows.map(\.indices), [0..<3, 3..<5])
    }

    @MainActor
    func testTrayStatusFitsOnOneLineInEveryLanguage() async {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let model = AppModel()
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            let available = TrayLayout.width - 2 * 18
            for (active, deleting) in [(0, 0), (12, 11)] {
                let rows = ChromeStatusRows(
                    counts: .init(readWrite: 36, readOnly: 12, unmounted: 10),
                    activity: .init(generalActivity: active, deleting: deleting),
                    pulse: false, compact: true
                )
                .environmentObject(model)
                let measured = NSHostingController(rootView: rows)
                    .sizeThatFits(in: CGSize(width: available, height: 100))
                XCTAssertLessThanOrEqual(measured.width, available, "\(language)")
                XCTAssertEqual(measured.height, 14, accuracy: 0.5, "\(language)")
            }
        }
    }

    @MainActor
    func testTrayDisconnectKeepsStatusRowHeightWithLongVolumeName() {
        let model = AppModel(settings: AppSettings(language: L10n.language), saveSettings: { _ in })
        let available = TrayLayout.width - 2 * 18
        func measure() -> CGSize {
            let chrome = ChromeControls { Color.clear.frame(width: 22, height: 22) }.environmentObject(model)
            return NSHostingController(rootView: chrome).sizeThatFits(in: CGSize(width: available, height: 100))
        }
        let original = measure()
        let disk = NTFSDevice(
            disk: "disk901s1", devicePath: "/dev/disk901s1", volume: "", volumeName: String(repeating: "备份", count: 60),
            volumeUuid: nil, isReadOnly: true, options: "", isMounted: true, isUnmounted: false,
            canFormat: false, capacity: nil
        )
        model.devices = [disk]
        model.notePhysicalRemoval(bsdName: disk.parentDisk)
        XCTAssertNotNil(model.trayDisconnects.current)
        let showing = measure()
        XCTAssertLessThanOrEqual(showing.width, available)
        XCTAssertEqual(showing.height, original.height, accuracy: 0.5)
    }

    @MainActor
    func testMainTabStatusFitsBesideAllTabs() async {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let model = AppModel()
        let contentWidth = WindowLayout.width - 2 * MainTabBar.inset - MainTabBar.gap
        let tabLimit = contentWidth - MainTabBar.minimumStatusWidth
        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            let buttons = MainTabButtons().environmentObject(model)
            let tabs = NSHostingController(rootView: buttons)
                .sizeThatFits(in: CGSize(width: tabLimit, height: 100))
            XCTAssertLessThanOrEqual(tabs.width, tabLimit, "\(language)")
            if language == .zhCN || language == .ru {
                XCTAssertEqual(tabs.width, NSHostingView(rootView: buttons).fittingSize.width, accuracy: 0.5, "\(language)")
            }
            let available = contentWidth - tabs.width
            for (rw, ro, unmounted, active, deleting) in [(4, 0, 0, 0, 0), (36, 12, 10, 12, 11)] {
                let rows = ChromeStatusRows(
                    counts: .init(readWrite: rw, readOnly: ro, unmounted: unmounted),
                    activity: .init(generalActivity: active, deleting: deleting),
                    pulse: false, compact: false
                )
                let ideal = NSHostingView(rootView: rows.fixedSize()).fittingSize
                let measured = NSHostingController(rootView: rows)
                    .sizeThatFits(in: CGSize(width: available, height: 100))
                XCTAssertLessThanOrEqual(measured.width, available, "\(language)")
                XCTAssertLessThanOrEqual(measured.height, 32.5, "\(language)")
                if language == .zhCN {
                    XCTAssertLessThan(measured.height, 20)
                    XCTAssertEqual(measured.width, ideal.width, accuracy: 0.5)
                }
            }
        }
    }

    @MainActor
    func testDevicesTabClickDuringScanAndAfterConfirmation() async throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let model = AppModel()
        L10n.apply(.zhCN)
        model.setTab(.dependencies)
        let root = NSHostingView(rootView: RootView().environmentObject(model))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: WindowLayout.width, height: WindowLayout.minHeight),
            styleMask: .titled, backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = root
        window.alphaValue = 0
        window.orderFront(nil)
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(100))
        root.layoutSubtreeIfNeeded()

        // 简体中文布局中第二个标签的中心；按标题和标签栏的实际高度定位。
        let titleHeight = NSHostingView(rootView: TitleChrome().environmentObject(model)).fittingSize.height
        let tabHeight = NSHostingView(rootView: MainTabBar().environmentObject(model)).fittingSize.height
        let point = NSPoint(x: MainTabBar.inset + 160, y: root.bounds.height - titleHeight - tabHeight / 2)
        func target() throws -> NSView {
            root.layoutSubtreeIfNeeded()
            let parent = try XCTUnwrap(root.superview)
            return try XCTUnwrap(root.hitTest(parent.convert(point, from: nil)))
        }
        func mouse(_ type: NSEvent.EventType) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1
            ))
        }
        let tab = try target()
        model.windowConfirm = WindowConfirm(
            title: "卸载", message: "", symbol: "eject", critical: true, confirmTitle: "确认",
            deviceAction: .unmount, action: {}
        )
        try await Task.sleep(for: .seconds(PopupMotion.duration + 0.05))
        let scrim = try target()
        XCTAssertFalse(scrim === tab, "确认时遮罩必须拦截标签点击")
        model.cancelWindowConfirm()
        try await Task.sleep(for: .milliseconds(20))
        let afterCancel = try target()
        guard afterCancel !== scrim else {
            return XCTFail("关闭确认框后仍由 \(type(of: scrim)) 拦截点击")
        }
        window.sendEvent(try mouse(.leftMouseDown))
        model.beginDeviceScan()
        root.layoutSubtreeIfNeeded()
        window.sendEvent(try mouse(.leftMouseUp))
        model.endDeviceScan(published: true)
        XCTAssertEqual(model.tab, .devices)
    }

    @MainActor
    func testConfirmationLocksBackgroundButKeepsVolumeListScrollable() async throws {
        let model = AppModel(saveSettings: { _ in })
        model.setTab(.devices)
        model.devices = (10...24).map { index in
            let disk = "disk\(index)s1"
            return NTFSDevice(
                disk: disk, devicePath: "/dev/\(disk)", volume: "", volumeName: disk,
                volumeUuid: disk, isReadOnly: true, options: "", isMounted: false,
                isUnmounted: true, canFormat: false, capacity: nil
            )
        }
        let root = NSHostingView(rootView: RootView().environmentObject(model))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: WindowLayout.width, height: WindowLayout.minHeight),
            styleMask: .titled, backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = root
        window.alphaValue = 0
        window.orderFront(nil)
        defer { window.close() }

        func scrollViews(in view: NSView) -> [NSScrollView] {
            if let scroll = view as? NSScrollView { return [scroll] }
            return view.subviews.flatMap { scrollViews(in: $0) }
        }
        func hit(at point: NSPoint) throws -> NSView {
            root.layoutSubtreeIfNeeded()
            let parent = try XCTUnwrap(root.superview)
            return try XCTUnwrap(root.hitTest(parent.convert(point, from: nil)))
        }
        func scrollDown(at point: NSPoint, units: CGScrollEventUnit = .pixel) async throws {
            let target = try hit(at: point)
            let event = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: units,
                                              wheelCount: 1, wheel1: units == .pixel ? -48 : -3,
                                              wheel2: 0, wheel3: 0))
            target.scrollWheel(with: try XCTUnwrap(NSEvent(cgEvent: event)))
            try await Task.sleep(for: .milliseconds(100))
        }

        try await Task.sleep(for: .milliseconds(100))
        root.layoutSubtreeIfNeeded()
        let page = try XCTUnwrap(scrollViews(in: root).first)
        // 保留窗口坐标而非滑块引用：禁用滚动期间系统可以移除原来的 NSScroller。
        func knobPoint() throws -> NSPoint {
            page.scrollerStyle = .legacy
            page.tile()
            let bar = try XCTUnwrap(page.verticalScroller)
            let knob = bar.rect(for: .knob)
            XCTAssertFalse(knob.isEmpty)
            let point = bar.convert(NSPoint(x: knob.midX, y: knob.midY), to: nil)
            XCTAssertTrue(try hit(at: point).isDescendant(of: bar))
            return point
        }
        let outside = page.convert(NSPoint(x: 60, y: page.bounds.midY), to: nil)
        try await scrollDown(at: outside)
        let offset = page.contentView.bounds.minY
        XCTAssertGreaterThan(offset, 0)
        let knob = try knobPoint()

        model.windowConfirm = WindowConfirm(
            title: "全推出", message: "", volumeRows: model.devices.map(\.volumeName),
            symbol: "eject", critical: true, confirmTitle: "确认", action: {}
        )
        try await Task.sleep(for: .seconds(PopupMotion.duration + 0.05))
        XCTAssertFalse(try hit(at: knob).isDescendant(of: page))
        try await scrollDown(at: outside, units: .line)
        try await scrollDown(at: outside)
        XCTAssertEqual(page.contentView.bounds.minY, offset, accuracy: 0.5)
        let list = try XCTUnwrap(scrollViews(in: root).first { $0 !== page })
        try await scrollDown(at: list.convert(NSPoint(x: list.bounds.midX, y: list.bounds.midY), to: nil))
        XCTAssertGreaterThan(list.contentView.bounds.minY, 0)
        XCTAssertEqual(page.contentView.bounds.minY, offset, accuracy: 0.5)

        model.cancelWindowConfirm()
        try await Task.sleep(for: .seconds(PopupMotion.duration + 0.05))
        root.layoutSubtreeIfNeeded()
        XCTAssertTrue(scrollViews(in: root).first === page)
        _ = try knobPoint()
        XCTAssertEqual(page.contentView.bounds.minY, offset, accuracy: 0.5)
        try await scrollDown(at: outside)
        XCTAssertGreaterThan(page.contentView.bounds.minY, offset)
    }

    @MainActor
    func testActivityChangesKeepMainHeaderAndTrayHeightStable() async {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let model = AppModel()
        L10n.apply(.zhCN)
        model.dependencies = DependencyStatus(swift: true, brew: true, macfuse: true, ntfs3g: true,
                                              macosVersion: true, isProbed: true)
        XCTAssertFalse(model.dependencies.missingCore)
        let metrics = TrayMetrics()
        func sizes() -> (main: CGSize, tabs: CGSize, tray: CGSize) {
            model.updateStatus()
            let title = TitleChrome().environmentObject(model)
            let tabs = NSHostingController(rootView: MainTabBar().environmentObject(model))
                .sizeThatFits(in: CGSize(width: WindowLayout.width, height: 100))
            let panel = TrayPopoverRoot(model: model, metrics: metrics) { _ in }
            return (NSHostingView(rootView: title).fittingSize, tabs, NSHostingView(rootView: panel).fittingSize)
        }
        model.beginDeviceScan()
        let scanning = sizes()
        model.endDeviceScan(published: true)
        let empty = sizes()
        XCTAssertEqual(scanning.main.height, empty.main.height, accuracy: 0.5)
        model.devices = ["disk6s2", "disk6s3"].map { disk in
            NTFSDevice(
                disk: disk, devicePath: "/dev/\(disk)", volume: "/Volumes/\(disk)", volumeName: disk,
                volumeUuid: nil, isReadOnly: false, options: "", isMounted: true,
                isUnmounted: false, canFormat: false, capacity: nil
            )
        }
        let idle = sizes()
        XCTAssertEqual(idle.main.height, empty.main.height, accuracy: 0.5)
        XCTAssertEqual(idle.tray.width, TrayLayout.width, accuracy: 0.5)
        for (active, deleting) in [(1, 0), (0, 1), (1, 1), (0, 0)] {
            var tracker = DiskActivityTracker()
            if deleting == 1 { tracker.note(.deleting, for: model.devices[1].devicePath) }
            model.publishActivity(.init(
                model.devices, ioDisks: [], copyingPaths: active == 1 ? [model.devices[0].volume] : [], tracker: tracker
            ))
            XCTAssertEqual(model.fleetActivity, .init(generalActivity: active, deleting: deleting))
            let current = sizes()
            XCTAssertEqual(current.main.height, idle.main.height, accuracy: 0.5)
            XCTAssertEqual(current.tabs.height, idle.tabs.height, accuracy: 0.5)
            XCTAssertLessThanOrEqual(current.tabs.width, WindowLayout.width)
            XCTAssertEqual(current.tray.height, idle.tray.height, accuracy: 0.5)
        }
    }

    @MainActor
    private func hostChrome(_ view: NSView, width: CGFloat) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: view.fittingSize.height),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.alphaValue = 0
        window.orderFront(nil)
        return window
    }

    @MainActor
    private func mouse(in window: NSWindow, x: CGFloat, y: CGFloat, drag dx: CGFloat = 0) throws {
        window.contentView?.layoutSubtreeIfNeeded()
        var events: [(NSEvent.EventType, CGFloat)] = [(.leftMouseDown, x)]
        if dx != 0 {
            events.append((.leftMouseDragged, x + dx / 2))
            events.append((.leftMouseDragged, x + dx))
        }
        events.append((.leftMouseUp, x + dx))
        for (type, x) in events {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: NSPoint(x: x, y: y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1
            )))
        }
    }

    @MainActor
    func testMusicCapsuleControlsSameTrackInMainAndTray() async throws {
        try requireHelpSpecialPack()
        let model = AppModel(settings: AppSettings(language: L10n.language), hasGuide: true) { _ in }
        let guide = try XCTUnwrap(model.guideAudio)
        defer { guide.stop() }
        let title = NSHostingView(rootView: TitleChrome().environmentObject(model))
        let tray = NSHostingView(rootView: TrayPopoverRoot(model: model, metrics: TrayMetrics()) { _ in })
        let mainWindow = hostChrome(title, width: WindowLayout.width)
        let trayWindow = hostChrome(tray, width: TrayLayout.width)
        defer { mainWindow.close(); trayWindow.close() }
        let originalTitle = title.fittingSize
        let originalTray = tray.fittingSize
        let radio = guide.radio
        radio.volume = 0
        radio.loadAudio()
        radio.seek(to: 12)
        radio.toggle()
        try XCTSkipUnless(radio.isPlaying, "Audio output unavailable")
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(title.fittingSize.height, originalTitle.height, accuracy: 0.5)
        XCTAssertEqual(tray.fittingSize, originalTray)

        // 主窗口七个常规图标靠右，托盘六个居中；胶囊在最左侧。
        let capsule: CGFloat = 50, step: CGFloat = 22 + 14
        let mainX = title.bounds.width - 18 - 7 * step - ProtectSlide.travel - capsule
        let trayX = (tray.bounds.width - 6 * step - ProtectSlide.travel - capsule) / 2
        let trayY = tray.bounds.height - 10 - 11
        try mouse(in: mainWindow, x: mainX + 14, y: title.bounds.height - 12 - 11)
        XCTAssertFalse(radio.isPlaying)
        XCTAssertTrue(guide.activePlayer === radio)
        try mouse(in: trayWindow, x: trayX + 14, y: trayY)
        XCTAssertTrue(radio.isPlaying)
        mainWindow.close()
        XCTAssertTrue(radio.isPlaying)
        try mouse(in: trayWindow, x: trayX + 37, y: trayY)
        XCTAssertNil(guide.activePlayer)
        XCTAssertEqual(radio.currentTime, 0)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(tray.fittingSize, originalTray)
    }

    @MainActor
    func testVideoCapsuleControlsSameMovieInMainAndTray() async throws {
        try requireHelpSpecialPack()
        let model = AppModel(settings: AppSettings(language: L10n.language), hasGuide: true) { _ in }
        let guide = try XCTUnwrap(model.guideAudio)
        defer { guide.stop() }
        let title = NSHostingView(rootView: TitleChrome().environmentObject(model))
        let tray = NSHostingView(rootView: TrayPopoverRoot(model: model, metrics: TrayMetrics()) { _ in })
        let mainWindow = hostChrome(title, width: WindowLayout.width)
        let trayWindow = hostChrome(tray, width: TrayLayout.width)
        defer { mainWindow.close(); trayWindow.close() }
        let originalTray = tray.fittingSize
        let url = try XCTUnwrap(L10n.resource("Help/cyberpunk2027/videos/Tears in Rain.mp4"))
        let movie = guide.movie(for: url)
        movie.player.isMuted = true
        model.setTab(.help)
        movie.toggle()
        model.setTab(.devices)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(tray.fittingSize, originalTray)
        XCTAssertTrue(guide.activeMovie === movie)
        let capsule: CGFloat = 50, step: CGFloat = 22 + 14
        let mainX = title.bounds.width - 18 - 7 * step - ProtectSlide.travel - capsule
        let trayX = (tray.bounds.width - 6 * step - ProtectSlide.travel - capsule) / 2
        let trayY = tray.bounds.height - 10 - 11
        try mouse(in: mainWindow, x: mainX + 14, y: title.bounds.height - 12 - 11)
        XCTAssertEqual(movie.phase, .paused)
        XCTAssertTrue(guide.activeMovie === movie)
        try mouse(in: trayWindow, x: trayX + 14, y: trayY)
        XCTAssertEqual(movie.phase, .playing)
        mainWindow.close()
        XCTAssertEqual(movie.phase, .playing)
        try mouse(in: trayWindow, x: trayX + 37, y: trayY)
        XCTAssertNil(guide.activeMovie)
        XCTAssertEqual(movie.phase, .poster)
        XCTAssertEqual(movie.position, 0)
        XCTAssertEqual(movie.player.rate, 0)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(tray.fittingSize, originalTray)
    }

    @MainActor
    func testProtectSlideLocksInTitleAndUnlocksInTray() async throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let model = AppModel(settings: AppSettings(), hasGuide: true) { _ in }
        let title = NSHostingView(rootView: TitleChrome().environmentObject(model))
        let tray = NSHostingView(rootView: TrayPopoverRoot(model: model, metrics: TrayMetrics()) { _ in })
        let mainWindow = hostChrome(title, width: WindowLayout.width)
        let trayWindow = hostChrome(tray, width: TrayLayout.width)
        defer { mainWindow.close(); trayWindow.close() }

        // 标题栏图标靠右，托盘图标居中。两处的盾牌均在第二位。
        let spacing: CGFloat = 14, icon: CGFloat = 22
        let step = icon + spacing
        let travel = ProtectSlide.travel
        let titleStart = title.bounds.width - 18 - 5 * step - icon / 2 - travel
        let trayRowWidth = 6 * step - spacing + travel
        let trayStart = (tray.bounds.width - trayRowWidth) / 2 + step + icon / 2 + travel

        XCTAssertEqual(model.settings.protectInteractionMode, .swipe)
        try await Task.sleep(for: .milliseconds(150))
        try mouse(in: mainWindow, x: titleStart, y: title.bounds.height - 12 - icon / 2, drag: travel)
        XCTAssertTrue(model.protectLocked)
        model.restoreStatusLock = true
        model.settings.protectInteractionMode = .longPress
        XCTAssertTrue(model.protectLocked)
        model.settings.protectInteractionMode = .swipe
        try await Task.sleep(for: .milliseconds(250))

        // 状态保护只锁定休眠模式，不应禁用托盘的赛博义眼。
        let trayY = tray.bounds.height - 10 - icon / 2
        let sleepMode = model.sleepMode
        try mouse(in: trayWindow, x: trayStart - travel - step, y: trayY)
        XCTAssertEqual(model.sleepMode, sleepMode)
        try mouse(in: trayWindow, x: trayStart + 3 * step, y: trayY)
        XCTAssertEqual(model.tab, .skins)
        XCTAssertTrue(model.protectLocked)
        XCTAssertTrue(model.restoreStatusLock)

        try mouse(in: trayWindow, x: trayStart, y: trayY, drag: -travel)
        XCTAssertFalse(model.protectLocked)
        XCTAssertFalse(model.restoreStatusLock)
    }

    @MainActor
    func testMouseDragReordersMainAndTrayInBothDirections() async throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        var saved: [[String]] = []
        let model = AppModel(saveSettings: { saved.append($0.deviceCardOrder ?? []) })
        model.settings.deviceCardOrder = nil
        model.dependencies = DependencyStatus(swift: true, brew: true, macfuse: true, ntfs3g: true,
                                              macosVersion: true, isProbed: true)
        model.devices = ["disk6s2", "disk6s3", "disk7s1"].map { disk in
            NTFSDevice(
                disk: disk, devicePath: "/dev/\(disk)", volume: "", volumeName: disk,
                volumeUuid: disk, isReadOnly: true, options: "", isMounted: false,
                isUnmounted: true, canFormat: false, capacity: nil
            )
        }
        model.toggleDisk("disk6")
        let disk = "disk6", volume = "/dev/disk7s1"
        let metrics = TrayMetrics()
        metrics.prepareForShow(deviceCount: model.deviceCards.count)
        let main = NSHostingView(rootView: DevicesPane().environmentObject(model))
        let tray = NSHostingView(rootView: TrayPopoverRoot(model: model, metrics: metrics) { _ in })
        func host(_ view: NSView, width: CGFloat) -> NSWindow {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: 620),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = view
            window.alphaValue = 0
            window.orderFront(nil)
            return window
        }
        let mainWindow = host(main, width: 960)
        let trayWindow = host(tray, width: TrayLayout.width)
        defer { mainWindow.close(); trayWindow.close() }

        func grip(_ id: String, in window: NSWindow) throws -> NSView {
            func find(_ view: NSView) -> NSView? {
                if view.identifier?.rawValue == "device-card-grip:\(id)" { return view }
                for child in view.subviews {
                    if let result = find(child) { return result }
                }
                return nil
            }
            let root = try XCTUnwrap(window.contentView)
            root.layoutSubtreeIfNeeded()
            return try XCTUnwrap(find(root), "未找到手柄：\(id)")
        }
        func center(_ view: NSView) -> NSPoint {
            view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
        }
        func drag(in window: NSWindow, from source: String, to target: String, cancel: Bool = false) throws {
            let handle = try grip(source, in: window)
            let start = center(handle)
            var end = center(try grip(target, in: window))
            end.x += 120  // 落在卡片内容区，而非另一个手柄上。
            let root = try XCTUnwrap(window.contentView)
            XCTAssertTrue(root.hitTest(root.superview!.convert(start, from: nil)) === handle)
            let events: [(NSEvent.EventType, NSPoint)] = [
                (.leftMouseDown, start), (.leftMouseDragged, end), (.leftMouseUp, cancel ? start : end)
            ]
            for (type, point) in events {
                let event = try XCTUnwrap(NSEvent.mouseEvent(
                    with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1
                ))
                window.sendEvent(event)
            }
        }

        try await Task.sleep(for: .milliseconds(250))
        try drag(in: mainWindow, from: disk, to: volume, cancel: true)
        XCTAssertTrue(saved.isEmpty)
        XCTAssertEqual(model.deviceCards.map(\.id), [disk, volume])
        try drag(in: mainWindow, from: disk, to: volume)
        XCTAssertEqual(model.deviceCards.map(\.id), [volume, disk])
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertGreaterThan(try center(grip(volume, in: trayWindow)).y, try center(grip(disk, in: trayWindow)).y)
        try drag(in: trayWindow, from: volume, to: disk)
        XCTAssertEqual(model.deviceCards.map(\.id), [disk, volume])
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertGreaterThan(try center(grip(disk, in: mainWindow)).y, try center(grip(volume, in: mainWindow)).y)
        XCTAssertEqual(saved.count, 2)

        let first = "/dev/disk6s2", second = "/dev/disk6s3"
        func assertExpanded(_ paths: [String], line: UInt = #line) {
            guard case .disk(let group) = model.deviceCards.first(where: { $0.id == disk }) else {
                return XCTFail("拖动后应保留整盘卡", line: line)
            }
            XCTAssertFalse(group.isCollapsed, line: line)
            XCTAssertEqual(group.volumes.map(\.devicePath), paths, line: line)
        }
        model.toggleDisk(disk)
        try await Task.sleep(for: .milliseconds(300))
        assertExpanded([first, second])
        try drag(in: mainWindow, from: first, to: second)
        assertExpanded([second, first])
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertGreaterThan(try center(grip(second, in: trayWindow)).y, try center(grip(first, in: trayWindow)).y)

        try drag(in: mainWindow, from: disk, to: volume)
        XCTAssertEqual(model.deviceCards.map(\.id), [volume, disk])
        assertExpanded([second, first])
        try await Task.sleep(for: .milliseconds(300))
        try drag(in: trayWindow, from: disk, to: volume)
        XCTAssertEqual(model.deviceCards.map(\.id), [disk, volume])
        assertExpanded([second, first])
        try await Task.sleep(for: .milliseconds(300))
        try drag(in: trayWindow, from: first, to: second)
        assertExpanded([first, second])
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertGreaterThan(try center(grip(first, in: mainWindow)).y, try center(grip(second, in: mainWindow)).y)
        XCTAssertEqual(saved.count, 6)
    }

    func testLegacyDiskColorsAreDroppedWithoutLosingDevicePreferences() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        var settings = AppSettings()
        settings.deviceCardOrder = ["pu:old-p2", "pu:old-p1"]
        settings.manuallyReadOnlyDevices = ["vu:old-v1"]
        SettingsStore.save(settings, to: url)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        legacy["showDiskGroupColors"] = true
        legacy["diskBadgeColors"] = ["pu:old-p1": "pine", "vu:old-v1": "pine"]
        legacy["diskBadgeLastSeen"] = ["pine": 1_700_000_000]
        try JSONSerialization.data(withJSONObject: legacy).write(to: url)

        let loaded = SettingsStore.load(from: url)
        XCTAssertEqual(loaded.deviceCardOrder, settings.deviceCardOrder)
        XCTAssertEqual(loaded.manuallyReadOnlyDevices, settings.manuallyReadOnlyDevices)
        SettingsStore.save(loaded, to: url)
        let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertNil(saved["showDiskGroupColors"])
        XCTAssertNil(saved["diskBadgeColors"])
        XCTAssertNil(saved["diskBadgeLastSeen"])
    }

    func testManualCardOrderMovesCollapsedGroupAndSurvivesRescan() throws {
        let volumes = ["disk6s2", "disk6s3", "disk7s1"].map { disk in
            NTFSDevice(
                disk: disk, devicePath: "/dev/\(disk)", volume: "", volumeName: "USB",
                volumeUuid: nil, partitionUuid: "id-\(disk)", isReadOnly: true, options: "",
                isMounted: false, isUnmounted: true, canFormat: false, capacity: nil
            )
        }
        let cards = DeviceFleetStatus.cards(in: volumes, collapsed: ["disk6"])
        typealias Order = DeviceFleetStatus.CardOrder
        let order = try XCTUnwrap(Order.moving("disk6", to: volumes[2].id, in: cards, keeping: []))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        var settings = AppSettings()
        settings.deviceCardOrder = order
        SettingsStore.save(settings, to: url)
        let restored = try XCTUnwrap(SettingsStore.load(from: url).deviceCardOrder)
        var renamed = volumes[2]
        renamed.disk = "disk9s1"
        renamed.devicePath = "/dev/disk9s1"
        renamed.volumeUuid = "later"
        let rescan = [volumes[1], renamed, volumes[0]]
        let expanded = Order.apply(restored, to: rescan)
        XCTAssertEqual(expanded, [renamed, volumes[0], volumes[1]])

        let rows = DeviceFleetStatus.cards(in: expanded, collapsed: [])
        XCTAssertEqual(rows.map(\.id), [renamed.devicePath, "disk6"])
        let reversed = try XCTUnwrap(Order.moving(volumes[1].id, to: volumes[0].id, in: rows, keeping: restored))
        let reordered = Order.apply(reversed, to: rescan)
        XCTAssertEqual(reordered, [renamed, volumes[1], volumes[0]])
        let updated = DeviceFleetStatus.cards(in: reordered, collapsed: [])
        let moved = try XCTUnwrap(Order.moving("disk6", to: renamed.id, in: updated, keeping: reversed))
        XCTAssertEqual(Order.apply(moved, to: rescan), [volumes[1], volumes[0], renamed])
        XCTAssertNil(Order.moving(renamed.id, to: renamed.id, in: updated, keeping: reversed))
        XCTAssertNil(Order.moving("disk6", to: volumes[0].id, in: updated, keeping: reversed))
        XCTAssertNil(Order.moving(volumes[0].id, to: renamed.id, in: updated, keeping: reversed))
        XCTAssertNil(Order.moving(renamed.id, to: volumes[0].id, in: updated, keeping: reversed))
        XCTAssertNil(Order.moving(volumes[1].id, to: volumes[0].id, in: cards, keeping: []))
    }

    @MainActor
    func testInterleavedDiskOrderOnlyAllowsVisibleSiblingsToMove() {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        var saved: [[String]] = []
        let model = AppModel(saveSettings: { saved.append($0.deviceCardOrder ?? []) })
        model.settings.deviceCardOrder = nil
        let volumes = ["disk5s2", "disk6s1", "disk5s1", "disk6s2"].map { disk in
            NTFSDevice(
                disk: disk, devicePath: "/dev/\(disk)", volume: "", volumeName: disk,
                volumeUuid: disk, isReadOnly: true, options: "", isMounted: false,
                isUnmounted: true, canFormat: false, capacity: nil
            )
        }
        model.devices = volumes
        let first = volumes[0].devicePath, second = volumes[2].devicePath
        let other = volumes[1].devicePath
        XCTAssertEqual(model.deviceCards.map(\.id), ["disk5", "disk6"])
        for (source, target) in [(first, other), (first, "disk6"), ("disk5", other)] {
            XCTAssertNil(DeviceFleetStatus.CardOrder.moving(source, to: target, in: model.deviceCards, keeping: []))
            model.moveDeviceCard(source, to: target)
        }
        model.toggleDisk("disk5")
        model.moveDeviceCard(second, to: first)
        XCTAssertTrue(saved.isEmpty)
        XCTAssertNil(model.settings.deviceCardOrder)
        model.toggleDisk("disk5")
        model.moveDeviceCard(second, to: first)
        model.moveDeviceCard("disk5", to: "disk6")
        XCTAssertEqual(saved.count, 2)
        model.devices = [volumes[0], volumes[1], volumes[3], volumes[2]]
        let cards = model.deviceCards
        XCTAssertEqual(cards.map(\.id), ["disk6", "disk5"])
        guard case .disk(let six) = cards.first, case .disk(let five) = cards.last else {
            return XCTFail("拖动后两块盘都应保留整盘卡")
        }
        XCTAssertEqual(six.volumes, [volumes[1], volumes[3]])
        XCTAssertEqual(five.volumes, [volumes[2], volumes[0]])
    }

    func testManualCardOrderKeepsOfflineSlotsAndAppendsNewVolumes() throws {
        let volumes = ["disk4s1", "disk5s1", "disk6s1", "disk7s1"].map { disk in
            NTFSDevice(
                disk: disk, devicePath: "/dev/\(disk)", volume: "", volumeName: "USB",
                volumeUuid: nil, isReadOnly: true, options: "", isMounted: false,
                isUnmounted: true, canFormat: false, capacity: nil
            )
        }
        typealias Order = DeviceFleetStatus.CardOrder
        let rows = volumes.prefix(3).map(DeviceFleetStatus.Card.volume)
        let first = try XCTUnwrap(Order.moving(rows[2].id, to: rows[0].id, in: rows, keeping: []))
        let online = [rows[2], rows[1]]
        let second = try XCTUnwrap(Order.moving(rows[2].id, to: rows[1].id, in: online, keeping: first))
        XCTAssertEqual(Order.apply(second, to: volumes), [volumes[1], volumes[0], volumes[2], volumes[3]])
        XCTAssertEqual(Order.apply([], to: volumes), volumes)
    }

    @MainActor
    func testDiskCollapseShrinksTrayButKeepsVolumesAndResetsOnRemoval() async throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let model = AppModel()
        // 这里验证默认扫描顺序，不读取本机同盘号设备的手动排序。
        model.settings.deviceCardOrder = nil
        L10n.apply(.zhCN)
        model.dependencies = DependencyStatus(swift: true, brew: true, macfuse: true, ntfs3g: true,
                                              macosVersion: true, isProbed: true)
        func volume(_ partition: String, _ suffix: String) -> NTFSDevice {
            var device = NTFSDevice(
                disk: partition, devicePath: "/dev/\(partition)", volume: "/Volumes/\(partition)",
                volumeName: String(repeating: "Long volume name ", count: 5) + suffix,
                volumeUuid: nil, isReadOnly: false, options: "", isMounted: true,
                isUnmounted: false, canFormat: false, capacity: Capacity(total: 100, used: 30, available: 70)
            )
            device.wholeDiskBytes = 128_000_000_000
            return device
        }
        let first = volume("disk6s2", "A")
        let second = volume("disk6s3", "B")
        model.devices = [first, second]
        XCTAssertTrue(model.sharedParentDisks.contains("disk6"))
        let metrics = TrayMetrics()
        var reportedSize = CGSize.zero
        let panel = NSHostingView(rootView: TrayPopoverRoot(model: model, metrics: metrics) { reportedSize = $0 })
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: panel.fittingSize),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = panel
        // 复用同一面板，等 SwiftUI 把新布局回传给窗口，避免测到上一次的 fittingSize。
        func nextSize(after previous: CGSize = .zero) async throws -> CGSize {
            for _ in 0..<100 {
                panel.layoutSubtreeIfNeeded()
                if reportedSize.height > 0, abs(reportedSize.height - previous.height) > 0.5 {
                    window.setContentSize(reportedSize)
                    return reportedSize
                }
                try await Task.sleep(for: .milliseconds(10))
            }
            XCTFail("托盘未回传变化后的尺寸：\(reportedSize)，上次为 \(previous)")
            return reportedSize
        }
        func assertGroup(_ volumes: [NTFSDevice], collapsed: Bool, line: UInt = #line) {
            let cards = model.deviceCards
            XCTAssertEqual(cards.map(\.id), ["disk6"], line: line)
            guard case .disk(let group) = cards.first else {
                return XCTFail("展开和折叠都应保留整盘卡", line: line)
            }
            XCTAssertEqual(group.isCollapsed, collapsed, line: line)
            XCTAssertEqual(group.volumes, volumes, line: line)
        }
        let expanded = try await nextSize()
        assertGroup([first, second], collapsed: false)
        model.toggleDisk("disk6")
        let collapsed = try await nextSize(after: expanded)
        XCTAssertEqual(collapsed.width, TrayLayout.width, accuracy: 0.5)
        XCTAssertLessThan(collapsed.height, expanded.height)
        assertGroup([first, second], collapsed: true)
        XCTAssertEqual(DeviceFleetStatus.Counts.tally(model.devices).readWrite, 2)
        model.devices = [second, first]
        assertGroup([second, first], collapsed: true)
        XCTAssertTrue(model.sharedParentDisks.contains("disk6"))
        model.toggleDisk("disk6")
        assertGroup([second, first], collapsed: false)
        let reopened = try await nextSize(after: collapsed)
        XCTAssertEqual(reopened.height, expanded.height, accuracy: 0.5)

        // 反复折叠同一块盘，检查每次上报的尺寸，而不只是最后一次的高度。
        for _ in 0..<5 {
            model.toggleDisk("disk6")
            let folded = try await nextSize(after: expanded)
            XCTAssertEqual(folded.height, collapsed.height, accuracy: 0.5)
            assertGroup([second, first], collapsed: true)
            model.toggleDisk("disk6")
            let unfolded = try await nextSize(after: folded)
            XCTAssertEqual(unfolded.height, expanded.height, accuracy: 0.5)
            assertGroup([second, first], collapsed: false)
        }

        for remaining in [[first], []] {
            model.toggleDisk("disk6")
            model.devices = remaining
            XCTAssertFalse(model.sharedParentDisks.contains("disk6"))
            XCTAssertEqual(model.deviceCards.map(\.id), remaining.map(\.devicePath))
            model.devices = [first, second]
            assertGroup([first, second], collapsed: false)
        }
    }
}
