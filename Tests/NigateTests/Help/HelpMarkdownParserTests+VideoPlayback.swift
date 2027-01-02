import AppKit
import AVFoundation
import SwiftUI
import XCTest
@testable import Nigate

private final class HelpWheelResponder: NSResponder {
    private(set) var events: [NSEvent] = []

    override func scrollWheel(with event: NSEvent) {
        events.append(event)
    }
}

private final class HelpArticleScrollView: NSScrollView {
    private(set) var events: [NSEvent] = []

    override func scrollWheel(with event: NSEvent) {
        events.append(event)
        super.scrollWheel(with: event)
    }
}

@MainActor
private func helpWheel(_ units: CGScrollEventUnit, y: Int32, x: Int32 = 0,
                       at screenPoint: NSPoint? = nil) throws -> NSEvent {
    let event = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: units,
                                      wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0))
    if let screenPoint {
        let top = try XCTUnwrap(NSScreen.screens.first).frame.maxY
        event.location = CGPoint(x: screenPoint.x, y: top - screenPoint.y)
    }
    return try XCTUnwrap(NSEvent(cgEvent: event))
}

// 合成滚轮没有目标窗口。仅在进程内入队、取出，让 hitTest 读到真实的 currentEvent。
@MainActor
private func makeCurrent(_ event: NSEvent) throws -> NSEvent {
    NSApp.postEvent(event, atStart: true)
    return try XCTUnwrap(NSApp.nextEvent(matching: NSEvent.EventTypeMask(type: event.type),
                                         until: Date(timeIntervalSinceNow: 0.5),
                                         inMode: .default, dequeue: true))
}

extension HelpMarkdownParserTests {
    @MainActor
    private func mountEndingTwoPlayer(in article: NSScrollView? = nil, audio: HelpGuideAudio? = nil) throws
        -> (window: NSWindow, host: NSView, view: NSView, player: AVPlayer) {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let blocks = HelpMarkdownParser.parse(try loadGuide(.zhCN, includeSpecial: true))
        let name = try XCTUnwrap(blocks.lazy.compactMap { block -> String? in
            guard case let .video(name) = block.content else { return nil }
            return name
        }.first, "Expected a standalone film in ending 2")
        let url = try XCTUnwrap(L10n.resource("Help/\(name)"))

        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 900),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let appeared = expectation(description: "HelpVideoView.onAppear")
        let host = NSHostingView(rootView: HelpVideoView(url: url)
            .environment(audio)
            .onAppear { appeared.fulfill() })
        host.sizingOptions = []
        if let article {
            window.contentView = article
            article.hasVerticalScroller = true
            host.frame = NSRect(x: 0, y: 0, width: article.contentSize.width, height: 1_800)
            article.documentView = host
            article.layoutSubtreeIfNeeded()
        } else {
            window.contentView = host
        }
        host.layoutSubtreeIfNeeded()
        wait(for: [appeared], timeout: 2)
        host.layoutSubtreeIfNeeded()

        let view = try XCTUnwrap(movieView(in: host), "Missing native AVPlayerView")
        let player = try XCTUnwrap(view.value(forKey: "player") as? AVPlayer)
        return (window, host, view, player)
    }

    // 不让测试直接链接 AVKit；播放器必须是项目自定义的 AVPlayerView 子类。
    @MainActor
    private func movieView(in view: NSView) -> NSView? {
        if let playerClass = NSClassFromString("AVPlayerView"), view.isKind(of: playerClass),
           String(describing: type(of: view)).contains("HelpMoviePlayerView") { return view }
        for child in view.subviews {
            if let match = movieView(in: child) { return match }
        }
        return nil
    }

    @MainActor
    private func clickMovie(in window: NSWindow, at point: NSPoint) throws {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1
            )))
        }
    }

    @MainActor
    private func waitForMovie(file: StaticString = #filePath, line: UInt = #line,
                              _ ready: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(6)
        while !ready(), ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(ready(), "等待视频状态超时", file: file, line: line)
    }

    @MainActor
    func testEndingTwoScrollMovesSamePlayerIntoMiniPlayerAndBack() async throws {
        try requireHelpSpecialPack()
        let url = try XCTUnwrap(L10n.resource("Help/cyberpunk2027/videos/Tears in Rain.mp4"))
        let guide = HelpGuideAudio()
        let movie = guide.movie(for: url)
        movie.player.isMuted = true
        movie.player.volume = 0.2
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 420),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { guide.stop(); window.close() }
        let host = NSHostingView(rootView: ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    HelpVideoView(url: url).id(url)
                    Color.clear.frame(height: 1600)
                }
            }
            .overlay {
                HelpMovieOverlay(movie: movie) { proxy.scrollTo(url, anchor: .top) }
            }
        }.environment(guide))
        host.sizingOptions = []
        window.contentView = host
        window.alphaValue = 0
        window.orderFront(nil)
        try await waitForMovie { movie.visibility == .visible && self.movieView(in: host) != nil }
        let inline = try XCTUnwrap(movieView(in: host))
        let document = try XCTUnwrap(inline.enclosingScrollView?.documentView)
        movie.toggle()
        try await waitForMovie { movie.player.timeControlStatus == .playing }
        document.scroll(NSPoint(x: 0, y: 900))
        try await waitForMovie { movie.presentation == .floating && self.movieView(in: host)?.enclosingScrollView == nil }
        host.layoutSubtreeIfNeeded()
        let floating = try XCTUnwrap(movieView(in: host))
        XCTAssertTrue(floating.value(forKey: "player") as? AVPlayer === movie.player)
        XCTAssertNil(inline.value(forKey: "player"))
        let frame = floating.convert(floating.bounds, to: nil)
        XCTAssertEqual(frame.minY, 16, accuracy: 1)
        XCTAssertEqual(frame.maxX, 324, accuracy: 1)
        XCTAssertEqual(frame.width, 308, accuracy: 1)
        XCTAssertEqual(frame.height, frame.width * 9 / 16, accuracy: 1)
        movie.toggle()
        XCTAssertEqual(movie.presentation, .floating)
        host.layoutSubtreeIfNeeded()
        // 暂停后小窗仍能操作，点第二个按钮返回原位，不应自动恢复播放。
        try clickMovie(in: window, at: NSPoint(x: frame.maxX - 85, y: frame.maxY - 23))
        try await waitForMovie { movie.presentation == .inline && self.movieView(in: host)?.enclosingScrollView != nil }
        let restored = try XCTUnwrap(movieView(in: host))
        XCTAssertTrue(restored.value(forKey: "player") as? AVPlayer === movie.player)
        XCTAssertTrue(movie.player.isMuted)
        XCTAssertEqual(movie.player.volume, 0.2, accuracy: 0.001)
        XCTAssertEqual(movie.phase, .paused)
        XCTAssertEqual(movie.player.rate, 0)
    }

    @MainActor
    func testEndingTwoReturnAcrossChaptersAndReopenGuide() async throws {
        try requireHelpSpecialPack()
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let suite = "NigateTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(settings: AppSettings(language: .zhCN), hasGuide: true, readingDefaults: defaults) { _ in }
        let guide = try XCTUnwrap(model.guideAudio)
        let movie = guide.movie(for: try XCTUnwrap(L10n.resource("Help/cyberpunk2027/videos/Tears in Rain.mp4")))
        movie.player.isMuted = true
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 540),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.alphaValue = 0.01
        defer { guide.stop(); window.close() }
        model.setTab(.help, helpAnchor: "#检查更新")
        let host = NSHostingView(rootView: HelpPane().environmentObject(model))
        host.sizingOptions = []
        window.contentView = host
        window.orderFront(nil)
        movie.toggle()
        try await waitForMovie { movie.presentation == .floating && self.movieView(in: host) != nil }
        movie.toggle()
        host.layoutSubtreeIfNeeded()
        let mini = try XCTUnwrap(movieView(in: host))
        let frame = mini.convert(mini.bounds, to: nil)
        XCTAssertGreaterThan(frame.minX, HelpContentsMotion.width)
        try clickMovie(in: window, at: NSPoint(x: frame.maxX - 85, y: frame.maxY - 23))
        try await waitForMovie { movie.visibility == .visible && movie.presentation == .inline }
        XCTAssertEqual(movie.phase, .paused)
        let inline = try XCTUnwrap(movieView(in: host))
        XCTAssertTrue(inline.value(forKey: "player") as? AVPlayer === movie.player)
        movie.toggle()
        model.setTab(.help, helpAnchor: "#检查更新")
        try await waitForMovie { movie.presentation == .floating && inline.window == nil }
        XCTAssertEqual(movie.phase, .playing)
        window.orderOut(nil)
        // AppKit 不主动排版已移出屏幕的窗口，手动推进 SwiftUI 视图更新。
        try await waitForMovie {
            host.layoutSubtreeIfNeeded()
            return self.movieView(in: host) == nil
        }
        XCTAssertGreaterThan(movie.player.rate, 0)
        let hiddenPosition = movie.position
        try await waitForMovie { movie.position > hiddenPosition + 0.1 }
        window.orderFront(nil)
        try await waitForMovie { self.movieView(in: host) != nil }
        XCTAssertTrue(guide.activeMovie === movie)
        XCTAssertEqual(movie.presentation, .floating)
        // 暂停让控件常显，通过真实的 × 停止，而不是直接调用 stop()。
        movie.toggle()
        host.layoutSubtreeIfNeeded()
        let reopened = try XCTUnwrap(movieView(in: host))
        XCTAssertTrue(reopened.value(forKey: "player") as? AVPlayer === movie.player)
        let bounds = reopened.convert(reopened.bounds, to: nil)
        try clickMovie(in: window, at: NSPoint(x: bounds.maxX - 23, y: bounds.maxY - 23))
        try await waitForMovie { self.movieView(in: host) == nil }
        XCTAssertNil(guide.activeMovie)
        XCTAssertEqual(movie.phase, .poster)
        XCTAssertEqual(movie.position, 0)
        XCTAssertEqual(movie.player.rate, 0)
    }

    @MainActor
    func testEndingTwoVisibilityAndAudioOnlyUntilReturn() async throws {
        try requireHelpSpecialPack()
        let guide = HelpGuideAudio()
        defer { guide.stop() }
        let url = try XCTUnwrap(L10n.resource("Help/cyberpunk2027/videos/Tears in Rain.mp4"))
        let movie = guide.movie(for: url)
        movie.player.isMuted = true
        func scroll(_ percent: CGFloat) {
            let size = CGSize(width: 200, height: 100)
            let viewport = CGRect(x: 0, y: 100 - percent, width: 200, height: 400)
            movie.updateVisibility(.init(size: size, viewport: viewport))
        }
        scroll(15)
        movie.toggle()
        XCTAssertFalse(movie.shouldFloat)
        scroll(14)
        XCTAssertTrue(movie.shouldFloat)
        let pending = Task { await movie.floatIfNeeded() }
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(movie.presentation, .inline)
        scroll(20)
        await pending.value
        XCTAssertEqual(movie.presentation, .inline)
        movie.setFullScreen(true)
        scroll(0)
        XCTAssertFalse(movie.shouldFloat)
        movie.setFullScreen(false)
        movie.toggle()
        XCTAssertFalse(movie.shouldFloat, "暂停的内嵌画面不应主动浮起")
        movie.toggle()
        await movie.floatIfNeeded()
        XCTAssertEqual(movie.presentation, .floating)
        scroll(59)
        XCTAssertEqual(movie.presentation, .floating)
        movie.listenOnly()
        scroll(0)
        XCTAssertFalse(movie.shouldFloat)
        XCTAssertEqual(movie.phase, .playing)
        XCTAssertTrue(guide.movie(for: url) === movie)
        scroll(60)
        XCTAssertEqual(movie.presentation, .inline)
        scroll(0)
        XCTAssertTrue(movie.shouldFloat)
        await movie.floatIfNeeded()
        movie.stop()
        XCTAssertEqual(movie.presentation, .inline)
        XCTAssertEqual(movie.phase, .poster)
        XCTAssertEqual(movie.position, 0)
        XCTAssertNil(guide.activeMovie)
    }

    @MainActor
    func testEndingTwoFailureReleasesFocusAfterRowIsGone() async throws {
        try requireHelpSpecialPack()
        let guide = HelpGuideAudio()
        defer { guide.stop() }
        let (window, _, _, player) = try mountEndingTwoPlayer(audio: guide)
        let item = try XCTUnwrap(player.currentItem)
        let url = try XCTUnwrap((item.asset as? AVURLAsset)?.url)
        let movie = guide.movie(for: url)
        player.isMuted = true
        movie.toggle()
        window.contentView = nil
        window.close()
        try await waitForMovie { movie.visibility == .outside }
        XCTAssertTrue(movie.shouldFloat)
        XCTAssertTrue(guide.activeMovie === movie)
        NotificationCenter.default.post(name: AVPlayerItem.failedToPlayToEndTimeNotification, object: item)
        try await waitForMovie { guide.activeMovie == nil }
        XCTAssertNil(player.currentItem)
        XCTAssertEqual(movie.phase, .poster)
        XCTAssertEqual(player.rate, 0)

        // 重试时沿用播放器，但旧项目迟到的通知不能中断新的播放。
        movie.toggle()
        let retry = try XCTUnwrap(player.currentItem)
        XCTAssertFalse(retry === item)
        NotificationCenter.default.post(name: AVPlayerItem.didPlayToEndTimeNotification, object: item)
        try await waitForMovie { player.timeControlStatus == .playing && movie.position > 0 }
        XCTAssertTrue(guide.activeMovie === movie)
        guide.stop()
        XCTAssertNil(guide.activeMovie)
        XCTAssertNil(player.currentItem)
        XCTAssertEqual(player.rate, 0)
        XCTAssertEqual(movie.position, 0)
    }

    @MainActor
    func testEndingTwoMountsPausedLocalAVPlayerView() async throws {
        let (window, host, view, player) = try mountEndingTwoPlayer()
        defer { window.close() }
        let video = try XCTUnwrap(L10n.resource("Help/cyberpunk2027/videos/Tears in Rain.mp4"))
        let poster = try XCTUnwrap(NSImage(contentsOf: video.deletingPathExtension().appendingPathExtension("jpg")))
        XCTAssertEqual(poster.size.width / poster.size.height, 16.0 / 9.0, accuracy: 0.01)
        let asset = try XCTUnwrap(player.currentItem?.asset as? AVURLAsset)
        XCTAssertTrue(asset.url.isFileURL)
        XCTAssertEqual(asset.url.standardizedFileURL, video.standardizedFileURL)
        let playable = try await asset.load(.isPlayable)
        XCTAssertTrue(playable, video.lastPathComponent)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertFalse(audio.isEmpty)
        XCTAssertFalse(player.isMuted)
        XCTAssertEqual(player.volume, 0.35, accuracy: 0.001)
        XCTAssertEqual(player.actionAtItemEnd, .pause)
        XCTAssertEqual(view.value(forKey: "showsFullScreenToggleButton") as? Bool, false)
        XCTAssertEqual(view.bounds.width, HelpImageLayout.filmWidth, accuracy: 1)
        XCTAssertEqual(view.bounds.height, view.bounds.width * 9 / 16, accuracy: 1)
        XCTAssertEqual(player.timeControlStatus, .paused)
        XCTAssertEqual(player.rate, 0)

        // AVKit 将空的 speeds 通过 KVC 返回为 nil，确认原生倍速菜单已隐藏。
        let nativeSpeeds = view.value(forKey: "speeds") ?? []
        XCTAssertEqual((nativeSpeeds as? [Any])?.count, 0)

        let narrowSize = NSSize(width: 340, height: 900)
        window.setContentSize(narrowSize)
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(host.bounds.size, narrowSize)

        // 窄窗口下播放器仍保持在宿主视图范围内。
        let frame = view.convert(view.bounds, to: host)
        XCTAssertTrue(host.bounds.contains(frame), "Player \(frame) outside host \(host.bounds)")
        XCTAssertEqual(frame.width, narrowSize.width, accuracy: 1)
        XCTAssertEqual(frame.height, frame.width * 9 / 16, accuracy: 1)
    }

    @MainActor
    func testEndingTwoCoverReplayAndBackgroundPlayback() async throws {
        let audio = HelpGuideAudio()
        let (window, host, view, player) = try mountEndingTwoPlayer(audio: audio)
        defer { audio.stop(); window.close() }
        let item = try XCTUnwrap(player.currentItem)
        player.isMuted = true // 测试不向系统扬声器输出声音。
        // AppKit 只会向已显示的窗口分发 SwiftUI 按钮的鼠标事件。
        window.alphaValue = 0
        window.orderFront(nil)
        try await waitForMovie { item.status != .unknown }
        XCTAssertEqual(item.status, .readyToPlay, "\(String(describing: item.error))")
        XCTAssertEqual(view.value(forKey: "controlsStyle") as? Int, 0)

        func clickCenter() throws {
            host.layoutSubtreeIfNeeded()
            let frame = view.convert(view.bounds, to: nil)
            try clickMovie(in: window, at: NSPoint(x: frame.midX, y: frame.midY))
        }

        // 缩短本次播放的终点，通过 AVFoundation 的真实结束通知驱动重播按钮。
        item.forwardPlaybackEndTime = CMTime(seconds: 0.3, preferredTimescale: 600)
        let ended = expectation(forNotification: AVPlayerItem.didPlayToEndTimeNotification, object: item)
        try clickCenter()
        await fulfillment(of: [ended], timeout: 5)
        try await waitForMovie { audio.activeMovie == nil }
        XCTAssertEqual(player.rate, 0)
        XCTAssertGreaterThan(player.currentTime().seconds, 0.2)
        XCTAssertEqual(view.value(forKey: "controlsStyle") as? Int, 0, "结束后不应恢复 AVKit 悬浮面板")
        item.forwardPlaybackEndTime = .invalid
        try clickCenter()
        for _ in 0..<60 where player.rate == 0 {
            try await Task.sleep(for: .milliseconds(30))
        }
        XCTAssertGreaterThan(player.rate, 0)
        let movie = try XCTUnwrap(audio.activeMovie)
        XCTAssertTrue(movie.player === player)
        window.contentView = nil
        window.close()
        XCTAssertGreaterThan(player.rate, 0)
        movie.toggle()
        XCTAssertTrue(audio.activeMovie === movie)
        XCTAssertEqual(player.rate, 0)
    }

    @MainActor
    func testEndingTwoLeftControlsAndSeekInNarrowWindow() async throws {
        let (window, host, view, player) = try mountEndingTwoPlayer()
        defer { player.pause(); window.close() }
        player.isMuted = true
        window.setContentSize(NSSize(width: 340, height: 600))
        window.alphaValue = 0
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        let frame = view.convert(view.bounds, to: nil)
        try clickMovie(in: window, at: NSPoint(x: frame.midX, y: frame.midY))
        for _ in 0..<100 where player.timeControlStatus != .playing {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(player.timeControlStatus, .playing)
        host.layoutSubtreeIfNeeded()
        // 在左下角依次点暂停和音量按钮；暂停后才解除测试静音。
        try clickMovie(in: window, at: NSPoint(x: frame.minX + 27, y: frame.minY + 15))
        let paused = player.timeControlStatus == .paused
        XCTAssertTrue(paused)
        guard paused else { return }
        host.layoutSubtreeIfNeeded()
        try clickMovie(in: window, at: NSPoint(x: frame.minX + 61, y: frame.minY + 15))
        XCTAssertFalse(player.isMuted)
        XCTAssertEqual(player.volume, 0.35, accuracy: 0.001)
        player.isMuted = true

        // 点击进度条中点，应跳到影片一半且不恢复播放。
        let duration = try XCTUnwrap(player.currentItem).duration
        XCTAssertTrue(duration.isNumeric)
        try clickMovie(in: window, at: NSPoint(x: frame.midX, y: frame.minY + 37))
        for _ in 0..<100 where abs(player.currentTime().seconds - duration.seconds / 2) > 0.1 {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(player.currentTime().seconds, duration.seconds / 2, accuracy: 0.1)
        XCTAssertEqual(player.timeControlStatus, .paused)
    }

    @MainActor
    func testEndingTwoFullScreenButtonRoundTrip() async throws {
        let (window, host, view, player) = try mountEndingTwoPlayer()
        defer { player.pause(); window.contentView = nil; window.close() }
        player.isMuted = true
        player.volume = 0.2
        window.alphaValue = 0
        window.orderFront(nil)
        let original = window.frame
        let frame = view.convert(view.bounds, to: nil)
        try clickMovie(in: window, at: NSPoint(x: frame.midX, y: frame.midY))
        for _ in 0..<100 where player.timeControlStatus != .playing {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(player.timeControlStatus, .playing)
        host.layoutSubtreeIfNeeded()
        // 点击片内控制栏右下角，而不是直接调用切换方法。
        try clickMovie(in: window, at: NSPoint(x: frame.maxX - 25, y: frame.minY + 17))
        func cinemaView() -> NSView? {
            for other in NSApp.windows where other !== window && other.isVisible {
                if let root = other.contentView, let stage = movieView(in: root),
                   stage.value(forKey: "player") as? AVPlayer === player { return stage }
            }
            return nil
        }
        for _ in 0..<50 where cinemaView() == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        // 等待内嵌画面被移除，防止刚进入全屏就被清理逻辑关闭。
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(150))
        let stage = try XCTUnwrap(cinemaView(), "点击后全屏窗口必须持续显示同一个播放器")
        let cinema = try XCTUnwrap(stage.window)
        let screen = try XCTUnwrap(cinema.screen)
        XCTAssertEqual(cinema.frame.size, screen.frame.size)
        XCTAssertEqual(window.frame, original)
        XCTAssertEqual(player.volume, 0.2, accuracy: 0.001)
        XCTAssertGreaterThan(player.rate, 0)
        let full = stage.convert(stage.bounds, to: nil)
        try clickMovie(in: cinema, at: NSPoint(x: full.maxX - 35, y: full.minY + 25))
        for _ in 0..<50 where cinemaView() != nil || movieView(in: host) == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertNil(cinemaView())
        let restored = try XCTUnwrap(movieView(in: host))
        XCTAssertTrue(restored.value(forKey: "player") as? AVPlayer === player)
        XCTAssertEqual(player.volume, 0.2, accuracy: 0.001)
        XCTAssertGreaterThan(player.rate, 0)
        XCTAssertEqual(window.frame, original)
    }

    @MainActor
    func testEndingTwoPlayerForwardsWheelWithoutEnclosingScrollView() throws {
        let (window, _, view, player) = try mountEndingTwoPlayer()
        defer { window.close() }
        XCTAssertNil(view.enclosingScrollView)
        let original = view.nextResponder
        let responder = HelpWheelResponder()
        view.nextResponder = responder
        defer { view.nextResponder = original }

        // 响应链中没有 NSScrollView，旧实现会直接丢弃这些事件。
        let pausedTime = player.currentTime()
        let events = try [helpWheel(.pixel, y: -32), helpWheel(.pixel, y: 0), helpWheel(.line, y: 2)]
        for (index, event) in events.enumerated() {
            view.scrollWheel(with: event)
            XCTAssertEqual(responder.events.count, index + 1)
            XCTAssertTrue(responder.events.last === event)
            XCTAssertEqual(player.timeControlStatus, .paused)
            XCTAssertEqual(player.rate, 0)
            XCTAssertEqual(CMTimeCompare(player.currentTime(), pausedTime), 0)
        }
    }

    @MainActor
    func testEndingTwoPlayerPassesWheelToArticle() throws {
        let article = HelpArticleScrollView()
        let (window, host, view, player) = try mountEndingTwoPlayer(in: article)
        defer { window.close() }
        XCTAssertTrue(view.enclosingScrollView === article)
        let parent = try XCTUnwrap(view.superview)
        let center = view.convert(view.bounds, to: host).midY
        host.scroll(NSPoint(x: 0, y: center - article.contentSize.height / 2))
        let pausedTime = player.currentTime()
        XCTAssertTrue(pausedTime.isNumeric)

        // 在画面中央和底部控制区取点，不依赖 AVKit 进度条的私有视图层级。
        let steps: [(CGScrollEventUnit, Int32)] = [(.pixel, -32), (.pixel, -16), (.line, -2),
                                                   (.pixel, 32), (.pixel, 16), (.line, 2), (.pixel, 0)]
        for nearControls in [false, true] {
            for (units, delta) in steps {
                let frame = view.convert(view.bounds, to: nil)
                let point = NSPoint(x: frame.midX, y: nearControls ? frame.minY + 12 : frame.midY)
                XCTAssertTrue(article.visibleRect.contains(article.convert(point, from: nil)))
                let screenPoint = window.convertPoint(toScreen: point)
                let event = try makeCurrent(helpWheel(units, y: delta, at: screenPoint))
                XCTAssertTrue(NSApp.currentEvent === event)
                XCTAssertEqual(event.hasPreciseScrollingDeltas, units == .pixel)
                XCTAssertEqual(event.scrollingDeltaY, CGFloat(delta))
                XCTAssertNil(view.hitTest(parent.convert(point, from: nil)))

                // 命中穿透与已锁定到播放器的连续滚轮是两条独立路径。
                let before = article.events.count
                view.scrollWheel(with: event)
                XCTAssertEqual(article.events.count, before + 1)
                XCTAssertTrue(article.events.last === event)
                XCTAssertEqual(player.timeControlStatus, .paused)
                XCTAssertEqual(player.rate, 0)
                XCTAssertEqual(CMTimeCompare(player.currentTime(), pausedTime), 0)
            }

            // 同一点在纯水平滚动时仍能命中，避免用播放器外的点误判穿透成功。
            let frame = view.convert(view.bounds, to: nil)
            let point = NSPoint(x: frame.midX, y: nearControls ? frame.minY + 12 : frame.midY)
            let horizontal = try makeCurrent(helpWheel(.pixel, y: 0, x: 16, at: window.convertPoint(toScreen: point)))
            XCTAssertNotEqual(horizontal.scrollingDeltaX, 0)
            XCTAssertNotNil(view.hitTest(parent.convert(point, from: nil)))
        }
    }
}
