import AVFoundation
import SwiftUI
import XCTest
@testable import Nigate

// 不实际弹窗，也能验证播放器响应卡片的播放/暂停指令。
private final class RadioTestWindow: NSWindow {
    override var occlusionState: NSWindow.OcclusionState { [.visible] }
}

final class HelpRadioPlayerTests: XCTestCase {
    @MainActor
    func testRustyDreamTimelineAndResources() throws {
        try requireHelpSpecialPack()
        let guide = HelpGuideAudio()
        let song = guide.song
        song.loadAudio()
        XCTAssertEqual(song.currentTrack?.url.lastPathComponent, "A Rusty Dream.mp3")
        let portrait = try XCTUnwrap(HelpImageLayout.url(for: HelpLyrics.portrait))
        XCTAssertNotNil(NSImage(contentsOf: portrait))
        XCTAssertFalse(song.isPlaying)
        XCTAssertNil(song.waveform)
        XCTAssertTrue(song.currentTrack?.url.isFileURL == true)
        XCTAssertEqual(song.duration, 300, accuracy: 1)
        let lyrics = HelpLyrics.song
        XCTAssertNil(lyrics.index(at: song.currentTime))
        XCTAssertEqual(lyrics.lines.first?.start, 2)
        XCTAssertEqual(lyrics.lines.first?.translation, "为何是这悲剧的终局？")
        let starts = lyrics.lines.map(\.start)
        XCTAssertEqual(starts, Set(starts).sorted())

        func seek(_ time: TimeInterval) throws -> HelpLyrics.Line {
            song.seek(to: time)
            XCTAssertEqual(song.currentTime, time, accuracy: 0.001)
            XCTAssertFalse(song.isPlaying)
            return lyrics.lines[try XCTUnwrap(lyrics.index(at: song.currentTime))]
        }
        XCTAssertEqual(try seek(4.999).text, "Why the tragic end?")
        XCTAssertEqual(try seek(5).text, "Why the broken soul?")
        XCTAssertEqual(try seek(17).text, "若你看见过")
        XCTAssertEqual(try seek(114.9).translation, "为何是这悲剧的终局？")
        let solo = try seek(115)
        XCTAssertEqual(solo.text, "Iris ribs")
        XCTAssertEqual(solo.translation, "鸢尾肋骨")
        XCTAssertTrue(solo.solo)
        XCTAssertFalse(try seek(145).solo)
        XCTAssertEqual(try seek(269).translation, "再也无人可依")
        let last = try seek(289.9)
        XCTAssertEqual(last.start, 285)
        XCTAssertEqual(last.translation, "记忆缄默")
        XCTAssertFalse(lyrics.inOutro(at: song.currentTime))
        song.seek(to: 290)
        XCTAssertTrue(lyrics.inOutro(at: song.currentTime))
        XCTAssertEqual(try seek(87.2).text, "请别定义我")
        XCTAssertFalse(lyrics.inOutro(at: song.currentTime))
        song.seek(to: song.duration)
        XCTAssertEqual(song.currentTime, 0)
        XCTAssertNil(lyrics.index(at: song.currentTime))
    }

    @MainActor
    func testStayAtYourHouseSceneTimingAndLinks() throws {
        XCTAssertNotNil(L10n.resource("Icons/spotify.svg"))
        XCTAssertEqual(HelpStayAtYourHouse.spotifyURL.absoluteString, "https://open.spotify.com/track/42W7fJXB7razFefTxMSyYp")
        let scenes = HelpStayAtYourHouse.scenes
        XCTAssertEqual(scenes.count, 9)
        XCTAssertEqual(Set(scenes.map(\.path)).count, scenes.count)
        let outro = try XCTUnwrap(scenes.last)
        XCTAssertTrue(outro.path.hasSuffix("/The-Lone-Dreamer.jpg"))
        XCTAssertEqual(outro.start, 241.72)
        XCTAssertEqual(HelpStayAtYourHouse.Frame(at: 241.71, reduceMotion: false).index, 7)
        XCTAssertEqual(HelpStayAtYourHouse.Frame(at: 241.72, reduceMotion: false).index, 8)
        let fade = HelpStayAtYourHouse.Frame(at: 33.75, reduceMotion: false)
        XCTAssertEqual(fade.blend, 0.5, accuracy: 0.001)
        let still = HelpStayAtYourHouse.Frame(at: 33.75, reduceMotion: true)
        XCTAssertEqual(still.scale, 1)
        XCTAssertEqual(still.blend, 0)
    }

    @MainActor
    func testStayAtYourHouseMediaAndTimeline() throws {
        try requireHelpSpecialPack()
        let player = HelpGuideAudio().stayAtYourHouse
        player.loadAudio()
        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.currentTrack?.url.lastPathComponent, "I Really Want to Stay at Your House.mp3")
        XCTAssertGreaterThan(player.duration, 238.72)
        let lyrics = HelpStayAtYourHouse.lyrics
        XCTAssertFalse(lyrics.lines.contains { $0.text.contains(#/\p{Han}/#) })
        XCTAssertNil(lyrics.index(at: 0))
        XCTAssertEqual(lyrics.lines.first?.start, 1.13)
        XCTAssertNotNil(lyrics.index(at: 91.95))
        XCTAssertNil(lyrics.index(at: 91.96))
        XCTAssertNil(lyrics.index(at: 204.59))
        XCTAssertNotNil(lyrics.index(at: 241.71))
        XCTAssertNil(lyrics.index(at: 241.72))
        XCTAssertTrue(lyrics.inOutro(at: 241.72))
        for (i, scene) in HelpStayAtYourHouse.scenes.enumerated().reversed() {
            let url = try XCTUnwrap(HelpImageLayout.url(for: scene.path))
            XCTAssertNotNil(NSImage(contentsOf: url))
            player.seek(to: scene.start)
            let frame = HelpStayAtYourHouse.Frame(at: player.currentTime, reduceMotion: false)
            XCTAssertEqual(frame.index, i)
            XCTAssertEqual(frame.blend, 0)
        }
        player.seek(to: player.duration)
        XCTAssertTrue(player.finished)
        XCTAssertEqual(HelpStayAtYourHouse.Frame(at: player.currentTime, reduceMotion: false).index, 8)
        player.seek(to: 35)
        XCTAssertFalse(player.finished)
        player.stop()
        XCTAssertEqual(player.currentTime, 0)
    }

    @MainActor
    func testStayAtYourHouseCardLoadsWithoutAutoplay() async throws {
        try requireHelpSpecialPack()
        _ = NSApplication.shared
        let guide = HelpGuideAudio()
        let player = guide.stayAtYourHouse
        defer { guide.stop() }
        let window = RadioTestWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 340),
                                     styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let card = HelpStayAtYourHouseCard(player: player, epilogue: "")
        let host = NSHostingView(rootView: card)
        host.sizingOptions = []
        window.contentView = host
        for _ in 0..<30 {
            host.layoutSubtreeIfNeeded()
            if player.duration > 0, player.controlsVisible { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertGreaterThan(player.duration, 0)
        XCTAssertTrue(player.controlsVisible)
        XCTAssertFalse(player.isPlaying)
        player.seek(to: 91.96)
        window.setContentSize(NSSize(width: 360, height: 260))
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(player.currentTime, 91.96, accuracy: 0.001)
        XCTAssertFalse(player.isPlaying)
    }

    func testHeartbeatFollowsTransientPeaksAndSeeking() throws {
        var peaks = Array(repeating: HelpRadioWaveform.Peak(), count: 270)
        peaks[30].low = -0.92
        peaks[60].high = 0.22
        let waveform = HelpRadioWaveform(secondsPerPeak: 1.0 / 30, peaks: peaks)
        let strong = waveform.heartbeat(at: 1)
        let soft = waveform.heartbeat(at: 2)
        XCTAssertEqual(try XCTUnwrap(strong.last).x, 1)
        XCTAssertEqual(try XCTUnwrap(strong.last).y, 1)
        XCTAssertLessThan(try XCTUnwrap(waveform.heartbeat(at: 31.0 / 30).last).y, 0)
        XCTAssertGreaterThan(try XCTUnwrap(soft.last).y, 0)
        XCTAssertLessThan(try XCTUnwrap(soft.last).y, 1)
        XCTAssertTrue(waveform.heartbeat(at: 7).allSatisfy { $0.y == 0 })
        XCTAssertEqual(waveform.heartbeat(at: 1), strong)
        XCTAssertTrue(waveform.heartbeat(at: -1).isEmpty)
    }

    @MainActor
    func testRustyDreamCardPreparesHeartbeatWithoutAutoplay() async throws {
        try requireHelpSpecialPack()
        _ = NSApplication.shared
        let guide = HelpGuideAudio()
        defer { guide.stop() }
        let song = guide.song
        let window = RadioTestWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 360),
                                     styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let suite = "HelpRadioPlayerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let host = NSHostingView(rootView: HelpLyricsCard(player: song).defaultAppStorage(defaults))
        host.sizingOptions = []
        window.contentView = host
        for _ in 0..<200 {
            host.layoutSubtreeIfNeeded()
            if song.duration > 0, song.controlsVisible, reduceMotion || song.waveform != nil { break }
            try await Task.sleep(for: .milliseconds(25))
        }
        XCTAssertTrue(song.controlsVisible)
        XCTAssertGreaterThan(song.duration, 0)
        XCTAssertFalse(song.isPlaying)
        if reduceMotion {
            XCTAssertNil(song.waveform)
            return
        }
        let waveform = try XCTUnwrap(song.waveform)
        song.volume = 0.6
        song.seek(to: 113)
        let trace = waveform.heartbeat(at: song.currentTime)
        XCTAssertTrue(trace.contains { $0.y > 0.25 })
        window.setContentSize(NSSize(width: 360, height: 360))
        host.layoutSubtreeIfNeeded()
        song.seek(to: 210)
        XCTAssertNotEqual(waveform.heartbeat(at: song.currentTime), trace)
        song.seek(to: 113)
        XCTAssertEqual(waveform.heartbeat(at: song.currentTime), trace)
        XCTAssertEqual(song.volume, 0.6)
        XCTAssertFalse(song.isPlaying)
    }

    @MainActor
    func testRustyDreamRespectsSavedHeartbeatSwitch() async throws {
        try requireHelpSpecialPack()
        _ = NSApplication.shared
        let suite = "HelpRadioPlayerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let key = "help.rustyDreamHeartbeatEnabled"
        defaults.set(false, forKey: key)
        let song = HelpGuideAudio().song
        defer { song.stop() }
        let window = RadioTestWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 360),
                                     styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: HelpLyricsCard(player: song).defaultAppStorage(defaults))
        host.sizingOptions = []
        window.contentView = host
        for _ in 0..<30 {
            host.layoutSubtreeIfNeeded()
            if song.duration > 0, song.controlsVisible { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertGreaterThan(song.duration, 0)
        XCTAssertNil(song.waveform)
        song.seek(to: 42)
        song.volume = 0.6
        defaults.set(true, forKey: key)
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            for _ in 0..<200 {
                host.layoutSubtreeIfNeeded()
                if song.waveform != nil { break }
                try await Task.sleep(for: .milliseconds(25))
            }
            XCTAssertNotNil(song.waveform)
        }
        XCTAssertEqual(song.currentTime, 42, accuracy: 0.001)
        XCTAssertEqual(song.volume, 0.6)
        XCTAssertFalse(song.isPlaying)
    }

    func testFractionalLyricsAndBracketedPassage() throws {
        let lyrics = HelpLyrics("""
        [ar:Artist]
        [00:03.225] 开场
        [01:09.10] 【One
        [01:10.215] Two】
        [01:13.900] 回来
        """)
        XCTAssertNil(lyrics.index(at: 3.224))
        XCTAssertEqual(lyrics.index(at: 3.225), 0)
        XCTAssertEqual(lyrics.lines.map(\.text), ["开场", "One", "Two", "回来"])
        XCTAssertEqual(lyrics.lines.map(\.solo), [false, true, true, false])
        XCTAssertEqual(lyrics.index(at: 70.214), 1)
        XCTAssertEqual(lyrics.index(at: 70.216), 2)
        XCTAssertFalse(lyrics.inOutro(at: 74))
        XCTAssertTrue(lyrics.inOutro(at: 77))
        XCTAssertNil(HelpLyrics("").index(at: 0))
    }

    func testRadioVolumeKnobTracksArcWithoutWrappingAcrossGap() {
        let minimum = CGPoint(x: 8, y: 32)
        let maximum = CGPoint(x: 32, y: 32)
        var turn = RadioVolumeDrag(start: minimum, volume: 0.35)
        XCTAssertEqual(turn.value(at: minimum), 0)
        XCTAssertEqual(turn.value(at: maximum), 0)
        XCTAssertEqual(turn.value(at: CGPoint(x: 20, y: 3)), 0.5)
        XCTAssertEqual(turn.value(at: CGPoint(x: 20, y: 20)), 0.5)
        XCTAssertEqual(turn.value(at: maximum), 1)
        XCTAssertEqual(turn.value(at: minimum), 1)
    }

    func testRadioVolumeKnobCenterDragIsRelativeAndClamped() {
        let center = CGPoint(x: 20, y: 20)
        var drag = RadioVolumeDrag(start: center, volume: 0.35)
        XCTAssertEqual(drag.value(at: center), 0.35)
        XCTAssertEqual(drag.value(at: CGPoint(x: 20, y: 4)), 0.45, accuracy: 0.001)
        XCTAssertEqual(drag.value(at: CGPoint(x: 20, y: -200)), 1)
        XCTAssertEqual(drag.value(at: CGPoint(x: 20, y: 200)), 0)
    }

    @MainActor
    func testGuidePlayersHaveIndependentVolumes() {
        let guide = HelpGuideAudio()
        guide.song.volume = 1
        guide.stayAtYourHouse.volume = 0.6
        XCTAssertEqual(guide.radio.volume, 0.35)
        guide.radio.volume = 0
        XCTAssertEqual(guide.song.volume, 1)
        XCTAssertEqual(guide.stayAtYourHouse.volume, 0.6)
    }

    @MainActor
    func testSongAndRadioSharePlaybackFocus() throws {
        try requireHelpSpecialPack()
        let guide = HelpGuideAudio()
        defer { guide.stop() }
        let players = [guide.radio, guide.song, guide.stayAtYourHouse]
        for player in players {
            player.volume = 0
            let track = try XCTUnwrap(player.currentTrack)
            player.loadAudio()
            guard player.duration > 0 else { return XCTFail("无法加载 \(track.url.lastPathComponent)") }
        }
        // 先确认全部资源可加载，再判断测试机是否有音频输出。
        for player in players {
            player.toggle()
            try XCTSkipUnless(player.isPlaying, "Audio output unavailable")
            XCTAssertTrue(guide.activePlayer === player)
        }
        XCTAssertFalse(guide.radio.isPlaying)
        XCTAssertFalse(guide.song.isPlaying)
        guide.stayAtYourHouse.controlsVisible = true
        XCTAssertTrue(guide.activePlayer === guide.stayAtYourHouse)
        let url = try XCTUnwrap(L10n.resource("Help/cyberpunk2027/videos/Tears in Rain.mp4"))
        let movie = guide.movie(for: url)
        movie.player.isMuted = true
        movie.toggle()
        XCTAssertFalse(guide.stayAtYourHouse.isPlaying)
        XCTAssertNil(guide.activePlayer)
        XCTAssertTrue(guide.activeMovie === movie)
        guide.stayAtYourHouse.seek(to: guide.stayAtYourHouse.duration)
        XCTAssertTrue(guide.activeMovie === movie)
        XCTAssertTrue(guide.stayAtYourHouse.finished)
        guide.stayAtYourHouse.toggle()
        XCTAssertNil(guide.activeMovie)
        XCTAssertEqual(movie.phase, .paused)
        XCTAssertEqual(movie.player.rate, 0)
        XCTAssertTrue(guide.activePlayer === guide.stayAtYourHouse)
        XCTAssertTrue(guide.stayAtYourHouse.isPlaying)
        XCTAssertLessThan(guide.stayAtYourHouse.currentTime, 1)
    }

    @MainActor
    func testGuideMusicSurvivesTabChangesAndStopsOnlyCurrentTrack() throws {
        try requireHelpSpecialPack()
        let settings = AppSettings(language: L10n.language)
        let model = AppModel(settings: settings, hasGuide: true) { _ in }
        let guide = try XCTUnwrap(model.guideAudio)
        defer { guide.stop() }
        model.setTab(.help)
        let radio = guide.radio
        radio.volume = 0
        radio.loadAudio()
        XCTAssertGreaterThan(radio.duration, 0)
        radio.seek(to: 12)
        XCTAssertNil(guide.activePlayer)
        radio.toggle()
        try XCTSkipUnless(radio.isPlaying, "Audio output unavailable")

        model.setTab(.devices)
        XCTAssertTrue(model.guideAudio?.activePlayer === radio)
        XCTAssertTrue(radio.isPlaying)
        guide.activePlayer?.toggle()
        XCTAssertFalse(radio.isPlaying)
        XCTAssertGreaterThanOrEqual(radio.currentTime, 11.9)
        model.setTab(.help)
        XCTAssertTrue(guide.activePlayer === radio)
        guide.activePlayer?.toggle()
        XCTAssertTrue(radio.isPlaying)
        XCTAssertGreaterThanOrEqual(radio.currentTime, 11.9)
        radio.pause()
        radio.nextTrack()
        XCTAssertTrue(guide.activePlayer === radio)
        XCTAssertFalse(radio.isPlaying)
        XCTAssertEqual(guide.activePlayer?.currentTrack?.title, "Gate K9")

        guide.song.loadAudio()
        guide.song.seek(to: 10)
        radio.seek(to: 8)
        guide.activePlayer?.stop()
        XCTAssertNil(guide.activePlayer)
        XCTAssertEqual(radio.currentTime, 0)
        XCTAssertEqual(guide.song.currentTime, 10)
        radio.previousTrack()
        XCTAssertNil(guide.activePlayer)
    }

    @MainActor
    func testLiteHasNoGuideAudio() {
        let lite = AppModel(settings: AppSettings(language: L10n.language), hasGuide: false) { _ in }
        XCTAssertNil(lite.guideAudio)
    }

    @MainActor
    func testNightCityBackgroundPlaybackAndSavedToggle() async throws {
        try requireHelpSpecialPack()
        _ = NSApplication.shared
        let url = try XCTUnwrap(L10n.resource("Help/cyberpunk2027/videos/Night City.mp4"))
        let playable = try await AVURLAsset(url: url).load(.isPlayable)
        guard playable else { return XCTFail("无法播放 \(url.lastPathComponent)") }
        try XCTSkipIf(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        let suite = "HelpRadioPlayerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let window = RadioTestWindow(contentRect: NSRect(x: 0, y: 0, width: 680, height: 520),
                                     styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }

        func card(_ state: ControlActiveState) -> some View {
            HelpRadioCard(transcript: HelpMarkdownText(source: "夜之城", font: .systemFont(ofSize: 14)))
                .environment(\.controlActiveState, state)
                .defaultAppStorage(defaults)
        }
        func videoLayer(in view: NSView) -> AVPlayerLayer? {
            if let layer = view.layer?.sublayers?.compactMap({ $0 as? AVPlayerLayer }).first { return layer }
            return view.subviews.lazy.compactMap { videoLayer(in: $0) }.first
        }
        func waitForPlayback(in view: NSView) async throws {
            for _ in 0..<100 {
                view.layoutSubtreeIfNeeded()
                if videoLayer(in: view)?.player?.timeControlStatus == .playing { return }
                try await Task.sleep(for: .milliseconds(20))
            }
            XCTFail("背景未开始播放")
        }
        let host = NSHostingView(rootView: card(.key))
        host.sizingOptions = []
        window.contentView = host
        try await waitForPlayback(in: host)
        let layer = try XCTUnwrap(videoLayer(in: host))
        let player = try XCTUnwrap(layer.player as? AVQueuePlayer)
        let asset = try XCTUnwrap(player.currentItem?.asset as? AVURLAsset)
        XCTAssertEqual(asset.url.standardizedFileURL, url.standardizedFileURL)
        XCTAssertEqual(layer.videoGravity, .resizeAspectFill)
        XCTAssertTrue(player.isMuted)
        XCTAssertEqual(player.timeControlStatus, .playing)

        host.rootView = card(.inactive)
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(player.timeControlStatus, .paused)

        host.rootView = card(.key)
        try await waitForPlayback(in: host)
        defaults.set(false, forKey: "help.radioVideoEnabled")
        for _ in 0..<100 {
            host.layoutSubtreeIfNeeded()
            if videoLayer(in: host) == nil, player.items().isEmpty { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertNil(videoLayer(in: host))
        XCTAssertEqual(player.timeControlStatus, .paused)
        XCTAssertTrue(player.items().isEmpty)

        // 重建卡片时沿用关闭偏好，直到重新开启才创建播放器。
        let reopened = NSHostingView(rootView: card(.key))
        reopened.sizingOptions = []
        window.contentView = reopened
        reopened.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(100))
        reopened.layoutSubtreeIfNeeded()
        XCTAssertNil(videoLayer(in: reopened))
        defaults.set(true, forKey: "help.radioVideoEnabled")
        try await waitForPlayback(in: reopened)
    }

    @MainActor
    func testRadioUsesDecodedSamplesAtPlaybackPosition() async throws {
        try requireHelpSpecialPack()
        let player = HelpRadioPlayer()
        let url = try XCTUnwrap(player.currentTrack?.url)
        XCTAssertEqual(url.lastPathComponent, "The Rebel Path.mp3")
        XCTAssertTrue(url.isFileURL)
        await player.prepare()
        let waveform = try XCTUnwrap(player.waveform)
        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.volume, 0.35)
        XCTAssertEqual(Double(waveform.peaks.count) * waveform.secondsPerPeak, player.duration, accuracy: 0.1)
        XCTAssertEqual(waveform.peak(at: 0, barsBack: 1), .init())

        // 独立解码开头一秒，逐段比对跳转后最右一根柱子和历史柱子的波峰、波谷。
        let file = try AVAudioFile(forReading: url)
        let rate = file.processingFormat.sampleRate
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                                    frameCapacity: AVAudioFrameCount(rate)))
        try file.read(into: buffer)
        let channels = try XCTUnwrap(buffer.floatChannelData)
        let framesPerBar = Int((rate * waveform.secondsPerPeak).rounded())
        let count = Int(buffer.frameLength) / framesPerBar
        XCTAssertGreaterThan(count, 1)
        player.seek(to: (Double(count) - 0.5) * waveform.secondsPerPeak)
        for bar in 0..<count {
            var expected = HelpRadioWaveform.Peak()
            for channel in 0..<Int(buffer.format.channelCount) {
                for frame in (bar * framesPerBar)..<((bar + 1) * framesPerBar) {
                    expected.low = min(expected.low, channels[channel][frame])
                    expected.high = max(expected.high, channels[channel][frame])
                }
            }
            let actual = waveform.peak(at: player.currentTime, barsBack: count - bar - 1)
            XCTAssertEqual(actual.low, expected.low, accuracy: 0.00001)
            XCTAssertEqual(actual.high, expected.high, accuracy: 0.00001)
        }
        XCTAssertTrue(waveform.peaks.contains { $0.high > 0.1 && $0.low < -0.1 })
        player.seek(to: player.duration / 2)
        XCTAssertEqual(player.currentTime, player.duration / 2, accuracy: 0.001)
        player.seek(to: player.duration)
        XCTAssertEqual(player.currentTime, 0)
        XCTAssertFalse(player.isPlaying)
    }

    @MainActor
    func testSwitchingTracksWrapsAndUsesEachTracksAudioAndWaveform() async throws {
        try requireHelpSpecialPack()
        let player = HelpRadioPlayer()
        XCTAssertEqual(player.currentTrack?.title, "The Rebel Path")
        player.volume = 0.2
        await player.prepare()
        let firstDuration = player.duration
        let firstWaveform = try XCTUnwrap(player.waveform)
        player.seek(to: 12)

        player.nextTrack()
        let track = try XCTUnwrap(player.currentTrack)
        XCTAssertEqual(track.title, "Gate K9")
        XCTAssertEqual(track.artist, "P.T. Adamczyk")
        XCTAssertEqual(track.album, "Cyberpunk 2077: Phantom Liberty (Original Score)")
        XCTAssertEqual(track.url.lastPathComponent, "Gate K9.mp3")
        XCTAssertFalse(player.isPlaying)
        XCTAssertFalse(player.failed)
        XCTAssertEqual(player.currentTime, 0)
        XCTAssertEqual(player.volume, 0.2)
        XCTAssertEqual(player.duration, try AVAudioPlayer(contentsOf: track.url).duration, accuracy: 0.01)
        XCTAssertNil(player.waveform)
        await player.prepare()
        let waveform = try XCTUnwrap(player.waveform)
        XCTAssertEqual(Double(waveform.peaks.count) * waveform.secondsPerPeak, player.duration, accuracy: 0.1)

        player.nextTrack()
        XCTAssertEqual(player.currentTrack?.title, "The Rebel Path")
        XCTAssertEqual(player.duration, firstDuration)
        XCTAssertEqual(player.waveform?.peaks, firstWaveform.peaks)
        player.previousTrack()
        XCTAssertEqual(player.currentTrack?.title, "Gate K9")
        XCTAssertEqual(player.waveform?.peaks, waveform.peaks)
    }

    @MainActor
    func testSwitchWhilePlayingStartsNewTrackAndKeepsVolume() throws {
        try requireHelpSpecialPack()
        let player = HelpRadioPlayer()
        player.volume = 0
        player.previousTrack()
        guard player.currentTrack?.title == "Gate K9", player.duration > 0 else {
            return XCTFail("无法加载 Gate K9.mp3")
        }
        player.seek(to: 30)
        player.toggle()
        defer { player.stop() }
        guard player.isPlaying else { throw XCTSkip("Audio output unavailable") }
        player.nextTrack()
        XCTAssertEqual(player.currentTrack?.title, "The Rebel Path")
        XCTAssertTrue(player.isPlaying)
        XCTAssertLessThan(player.currentTime, 1)
        XCTAssertEqual(player.volume, 0)
    }

    @MainActor
    func testMoviePausesRadioAndStopResetsPosition() async throws {
        try requireHelpSpecialPack()
        let guide = HelpGuideAudio()
        defer { guide.stop() }
        let player = guide.radio
        let track = try XCTUnwrap(player.currentTrack)
        player.volume = 0
        await player.prepare()
        guard player.duration > 0 else { return XCTFail("无法加载 \(track.url.lastPathComponent)") }
        player.seek(to: 2)
        player.toggle()
        guard player.isPlaying else { throw XCTSkip("Audio output unavailable") }
        let movie = guide.movie(for: try XCTUnwrap(L10n.resource("Help/cyberpunk2027/videos/Tears in Rain.mp4")))
        movie.player.isMuted = true
        movie.toggle()
        XCTAssertFalse(player.isPlaying)
        movie.stop()
        XCTAssertNil(guide.activeMovie)
        XCTAssertFalse(player.isPlaying)
        XCTAssertGreaterThanOrEqual(player.currentTime, 1.9)
        player.stop()
        XCTAssertEqual(player.currentTime, 0)
    }
}
