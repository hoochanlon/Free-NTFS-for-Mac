import Foundation

/// 行级时间轴不维护游标，暂停、反向拖动和离屏后都能直接从音频时间恢复。
struct HelpLyrics: Sendable {
    static let title = "A Rusty Dream"
    static let spotifyURL = URL(string: "https://open.spotify.com/track/5YydpmBjuoy7I83WhopF9i")!
    static let portrait = "cyberpunk2027/figures/edgerunners 2/Talia Yang.jpg"
    static var song: HelpLyrics { HelpLyrics.load(title, fallback: title + " (from Cyberpunk_ Edgerunners 2)") }

    static func load(_ name: String, fallback: String? = nil) -> HelpLyrics {
        let url = L10n.resource("Help/cyberpunk2027/lyrics/\(name).lrc")
            ?? fallback.flatMap { L10n.resource("Help/cyberpunk2027/lyrics/\($0).lrc") }
        let source = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        return HelpLyrics(source ?? "", title: name)
    }

    struct Line: Sendable {
        let start: TimeInterval
        let text: String
        let solo: Bool
        var translation: String?
    }

    let lines: [Line]
    private let outroStart: TimeInterval?
    private let clearTimes: [TimeInterval]

    init(_ source: String, title: String = HelpLyrics.title) {
        var solo = false
        var clears: [TimeInterval] = []
        var entries: [Line] = []
        for raw in source.split(whereSeparator: \.isNewline) {
            guard let stamp = raw.prefixMatch(of: #/\[(\d+):([0-5]\d(?:\.\d+)?)\]/#),
                  let minutes = Double(stamp.1), let seconds = Double(stamp.2) else { continue }
            var text = raw[stamp.range.upperBound...].trimmingCharacters(in: .whitespaces)
            if entries.isEmpty, text.hasPrefix(title + " - ") || text.hasPrefix("以下歌词翻译")
                || text.hasPrefix("Composed by") || text.hasPrefix("Produced by") { continue }

            // 毫秒版用【】圈出短词段，双语版则每行一组英文短词。
            if text.hasPrefix("【") {
                solo = true
                text.removeFirst()
            }
            let isSolo = solo || text.wholeMatch(of: #/[A-Za-z]+ [A-Za-z]+/#) != nil
            if text.hasSuffix("】") {
                solo = false
                text.removeLast()
            }
            // 先对齐到微秒，避免 60 + 31.96 比直接跳转的 91.96 多一个浮点尾差。
            let start = ((minutes * 60 + seconds) * 1_000_000).rounded() / 1_000_000
            if text.isEmpty {
                clears.append(start)
            } else {
                entries.append(Line(start: start, text: text, solo: isSolo))
            }
        }

        // 双语版的译文标在英文句末，紧挨着同一秒开始的下一句（也可能是中文原唱）。
        // 保留同秒行的原始顺序，只把译文合并到上一句，末行的时间则是尾奏起点。
        entries.sort { $0.start < $1.start }
        var result: [Line] = []
        var hasEndStamps = false
        for (i, entry) in entries.enumerated() {
            let nextStart = i + 1 < entries.count ? entries[i + 1].start : nil
            if let previous = result.last, previous.translation == nil,
               previous.text.contains(#/[A-Za-z]/#), entry.text.contains(#/\p{Han}/#),
               entry.start == previous.start || entry.start == nextStart || (nextStart == nil && hasEndStamps) {
                result[result.count - 1].translation = entry.text
                if entry.start > previous.start { hasEndStamps = true }
            } else {
                result.append(entry)
            }
        }
        lines = result
        clearTimes = clears.sorted()
        if let last = result.last, let end = entries.last?.start {
            outroStart = clearTimes.first { $0 > last.start } ?? (end > last.start ? end : last.start + 2.5)
        } else {
            outroStart = nil
        }
    }

    func index(at time: TimeInterval) -> Int? {
        guard let index = lines.lastIndex(where: { $0.start <= time }) else { return nil }
        // 空时间戳只清屏，不占歌词行，也不依赖上一次播放的位置。
        if let clear = clearTimes.last(where: { $0 <= time }), clear > lines[index].start { return nil }
        return index
    }

    // 最后一句之后仍有一段尾奏。淡出以播放头为准，不另外启动定时器。
    func inOutro(at time: TimeInterval) -> Bool {
        guard let outroStart else { return false }
        return time >= outroStart
    }
}
