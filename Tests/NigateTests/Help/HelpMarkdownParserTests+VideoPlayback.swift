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
    private func mountEndingTwoPlayer(in article: NSScrollView? = nil) throws
        -> (window: NSWindow, host: NSView, view: NSView, player: AVPlayer) {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let blocks = HelpMarkdownParser.parse(try loadGuide(.zhCN, includeSpecial: true))
        let (blockID, monologue) = try XCTUnwrap(blocks.lazy.compactMap { block -> (Int, HelpMonologue)? in
            guard case let .monologue(value) = block.content, value.videoName == "Roy Batty.mp4" else { return nil }
            return (block.id, value)
        }.first, "Expected a Roy Batty monologue in ending 2")

        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 900),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let appeared = expectation(description: "HelpMonologueCard.onAppear")
        let host = NSHostingView(rootView: HelpMonologueCard(
            monologue: monologue, blockID: blockID, font: .systemFont(ofSize: 14),
            originalHighlights: .init(), attributionHighlights: .init()
        ).onAppear { appeared.fulfill() })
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

        // 不让测试直接链接 AVKit；播放器必须是项目自定义的 AVPlayerView 子类。
        let playerClass: AnyClass = try XCTUnwrap(NSClassFromString("AVPlayerView"))
        func playerView(in view: NSView) -> NSView? {
            if view.isKind(of: playerClass), String(describing: type(of: view)).contains("HelpMoviePlayerView") {
                return view
            }
            return view.subviews.lazy.compactMap { playerView(in: $0) }.first
        }
        let view = try XCTUnwrap(playerView(in: host), "Missing native AVPlayerView")
        let player = try XCTUnwrap(view.value(forKey: "player") as? AVPlayer)
        return (window, host, view, player)
    }

    @MainActor
    func testEndingTwoMountsPausedLocalAVPlayerView() async throws {
        let (window, host, view, player) = try mountEndingTwoPlayer()
        defer { window.close() }
        let video = try XCTUnwrap(L10n.resource("Help/cyberpunk2027/videos/Roy Batty.mp4"))
        let asset = try XCTUnwrap(player.currentItem?.asset as? AVURLAsset)
        XCTAssertTrue(asset.url.isFileURL)
        XCTAssertEqual(asset.url.standardizedFileURL, video.standardizedFileURL)
        let playable = try await asset.load(.isPlayable)
        XCTAssertTrue(playable, video.lastPathComponent)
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
