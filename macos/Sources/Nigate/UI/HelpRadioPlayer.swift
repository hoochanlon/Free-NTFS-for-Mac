import Accelerate
import AVFoundation
import Observation

/// 每根柱子保存一小段 PCM 的正负峰值，不保留解码后的整首音频。
struct HelpRadioWaveform: Sendable {
    struct Peak: Equatable, Sendable {
        var low: Float = 0
        var high: Float = 0
    }

    let secondsPerPeak: TimeInterval
    let peaks: [Peak]

    // 从播放头向过去取样。拖动、重新进入视口或掉帧时都不需要重建历史。
    func peak(at time: TimeInterval, barsBack: Int) -> Peak {
        let index = Int(time / secondsPerPeak) - barsBack
        return peaks.indices.contains(index) ? peaks[index] : Peak()
    }

    static func read(from url: URL) throws -> Self {
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        let format = file.processingFormat
        let frames = AVAudioFrameCount(max(1, (format.sampleRate / 30).rounded()))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let channels = buffer.floatChannelData else { throw CocoaError(.fileReadCorruptFile) }

        var peaks: [Peak] = []
        while file.framePosition < file.length {
            try Task.checkCancellation()
            try file.read(into: buffer, frameCount: frames)
            guard buffer.frameLength > 0 else { break }
            var peak = Peak()
            for channel in 0..<Int(format.channelCount) {
                // 各声道分别取极值，避免左右反相的信号被平均成静音。
                let samples = UnsafeBufferPointer(start: channels[channel], count: Int(buffer.frameLength))
                peak.low = min(peak.low, vDSP.minimum(samples))
                peak.high = max(peak.high, vDSP.maximum(samples))
            }
            peaks.append(peak)
        }
        guard !peaks.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        return Self(secondsPerPeak: Double(frames) / format.sampleRate, peaks: peaks)
    }
}

struct HelpRadioTrack: Sendable {
    let title: String
    let artist: String
    let album: String
    let url: URL

    init?(title: String, artist: String, album: String) {
        guard let url = L10n.resource("Help/cyberpunk2027/music/\(title).mp3") else { return nil }
        self.title = title
        self.artist = artist
        self.album = album
        self.url = url
    }
}

/// 各卡片独立保留播放位置，但和手册里的电影共用一个发声位置。
@MainActor @Observable
final class HelpPlaybackFocus {
    // 暂停仍保留当前曲目；只有停止、播完或播放失败才释放。
    weak var audio: HelpRadioPlayer?
    weak var movie: HelpMovie?

    func activate(_ next: HelpMovie) {
        if movie !== next { movie?.relinquishFocus() }
        audio?.pause()
        audio = nil
        movie = next
    }

    func activate(_ next: HelpRadioPlayer) {
        movie?.relinquishFocus()
        movie = nil
        if audio !== next { audio?.pause() }
        audio = next
    }
}

@MainActor @Observable
final class HelpGuideAudio {
    private let focus = HelpPlaybackFocus()
    @ObservationIgnored private var movies: [URL: HelpMovie] = [:]
    var activePlayer: HelpRadioPlayer? { focus.audio }
    var activeMovie: HelpMovie? { focus.movie }

    let radio: HelpRadioPlayer
    let song: HelpRadioPlayer
    let stayAtYourHouse: HelpRadioPlayer

    init() {
        radio = HelpRadioPlayer(focus: focus)
        let track = HelpRadioTrack(title: HelpLyrics.title, artist: "DOUDOU", album: "Cyberpunk: Edgerunners 2")
        song = HelpRadioPlayer(playlist: [track].compactMap { $0 }, focus: focus)
        let house = HelpRadioTrack(title: HelpStayAtYourHouse.title, artist: HelpStayAtYourHouse.artist,
                                   album: "Cyberpunk 2077: Radio, Vol. 2")
        stayAtYourHouse = HelpRadioPlayer(playlist: [house].compactMap { $0 }, focus: focus, holdsLastFrame: true)
    }

    // 正文只挂载视口附近的行。按资源复用会话，换章、切标签或关闭窗口都不销毁播放器。
    func movie(for url: URL) -> HelpMovie {
        if let movie = movies[url] { return movie }
        let movie = HelpMovie(url: url, focus: focus)
        movies[url] = movie
        return movie
    }

    func stop() {
        for movie in movies.values { movie.stop() }
        movies.removeAll()
        for player in [radio, song, stayAtYourHouse] { player.stop() }
    }
}

/// 播放独立于手册和窗口；只有可见的波形和进度条轮询播放时钟。
@MainActor @Observable
final class HelpRadioPlayer: NSObject, AVAudioPlayerDelegate {
    static var tracks: [HelpRadioTrack] { [
        HelpRadioTrack(title: "The Rebel Path", artist: "Marcin Przybyłowicz",
                       album: "Cyberpunk 2077 Soundtrack"),
        HelpRadioTrack(title: "Gate K9", artist: "P.T. Adamczyk",
                       album: "Cyberpunk 2077: Phantom Liberty (Original Score)")
    ].compactMap { $0 } }

    private let playlist: [HelpRadioTrack]
    private let focus: HelpPlaybackFocus
    private var trackIndex = 0
    var currentTrack: HelpRadioTrack? { playlist.isEmpty ? nil : playlist[trackIndex] }

    private let holdsLastFrame: Bool

    init(playlist: [HelpRadioTrack] = HelpRadioPlayer.tracks, focus: HelpPlaybackFocus = HelpPlaybackFocus(),
         holdsLastFrame: Bool = false) {
        self.playlist = playlist
        self.focus = focus
        self.holdsLastFrame = holdsLastFrame
        super.init()
    }

    @ObservationIgnored private var audio: AVAudioPlayer?
    private var pausedTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private var waveforms: [URL: HelpRadioWaveform] = [:]
    var waveform: HelpRadioWaveform? { currentTrack.flatMap { waveforms[$0.url] } }
    private(set) var isPlaying = false
    private(set) var failed = false
    var controlsVisible = false
    var volume: Float = 0.35 {
        didSet { audio?.volume = volume }
    }

    var currentTime: TimeInterval { isPlaying ? audio?.currentTime ?? 0 : pausedTime }
    var finished: Bool { duration > 0 && pausedTime == duration && !isPlaying }

    func previousTrack() { changeTrack(by: -1) }
    func nextTrack() { changeTrack(by: 1) }

    private func changeTrack(by offset: Int) {
        let count = playlist.count
        guard count > 1 else { return }
        let resume = isPlaying
        // 暂停时切歌仍能用胶囊继续播放；未播放过的卡片切歌不抢焦点。
        let wasActive = focus.audio === self
        audio?.delegate = nil
        stop()
        audio = nil
        duration = 0
        trackIndex = (trackIndex + offset + count) % count
        loadAudio()
        if resume {
            toggle()
        } else if wasActive, !failed {
            focus.audio = self
        }
    }

    func loadAudio() {
        guard audio == nil else { return }
        guard let track = currentTrack,
              let player = try? AVAudioPlayer(contentsOf: track.url), player.duration > 0 else {
            failed = true
            return
        }
        player.volume = volume
        player.delegate = self
        audio = player
        duration = player.duration
        failed = false
    }

    func prepare() async {
        guard !Task.isCancelled, let url = currentTrack?.url else { return }
        loadAudio()
        guard audio != nil, waveform == nil else { return }
        // 按曲目缓存峰值，切歌时旧任务即使稍后完成也不会串到新歌。
        let analysis = Task.detached(priority: .utility) { try HelpRadioWaveform.read(from: url) }
        await withTaskCancellationHandler {
            if let result = try? await analysis.value, !Task.isCancelled { waveforms[url] = result }
        } onCancel: {
            analysis.cancel()
        }
    }

    func toggle() {
        if isPlaying {
            pause()
        } else if let audio {
            if finished { seek(to: 0) }
            focus.activate(self)
            isPlaying = audio.play()
            failed = !isPlaying
            if failed, focus.audio === self { focus.audio = nil }
        }
    }

    func pause() {
        guard isPlaying, let audio else { return }
        audio.pause()
        pausedTime = audio.currentTime
        isPlaying = false
    }

    func seek(to seconds: TimeInterval) {
        guard let audio, seconds.isFinite else { return }
        if seconds >= duration {
            finish()
            return
        }
        pausedTime = max(0, seconds)
        audio.currentTime = pausedTime
    }

    func stop() {
        audio?.stop()
        audio?.currentTime = 0
        pausedTime = 0
        isPlaying = false
        if focus.audio === self { focus.audio = nil }
    }

    private func finish() {
        stop()
        // 保留的是展示时间；底层音频已归零，重播时从头开始。
        if holdsLastFrame { pausedTime = duration }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let source = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let audio = self.audio, ObjectIdentifier(audio) == source,
                  self.isPlaying, !audio.isPlaying else { return }
            if flag { self.finish() } else { self.stop() }
            self.failed = !flag
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        let source = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let audio = self.audio, ObjectIdentifier(audio) == source else { return }
            self.stop()
            self.failed = true
        }
    }
}
