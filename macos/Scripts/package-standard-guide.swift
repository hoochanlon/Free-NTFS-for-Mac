import Foundation

// 只生成打包暂存目录，不能覆盖源手册、SwiftPM 缓存或上一次的产物。
func fail(_ message: String) -> Never {
    fputs("指南打包失败：\(message)\n", stderr)
    exit(1)
}

guard CommandLine.arguments.count == 3 else {
    fail("用法：package-standard-guide.swift <源 Help 目录> <新 Help 目录>")
}
let source = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let target = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
let fm = FileManager.default
let guides = try fm.contentsOfDirectory(atPath: source.path).filter {
    $0.hasPrefix("help.") && $0.hasSuffix(".md")
}
guard guides.contains("help.md") else { fail("缺少备用手册 help.md") }
try fm.createDirectory(at: target, withIntermediateDirectories: false)

var media = Set<String>()
for name in guides {
    let text = try String(contentsOf: source.appendingPathComponent(name), encoding: .utf8)
    // 各语言的特别篇标题不同，但都以 2027 结尾。结构不符合预期时停止，避免误删正文。
    let chapters = text.matches(of: #/(?m)^## [^\r\n]+/#)
    guard chapters.count == 8, let special = chapters.last, special.output.hasSuffix(" 2027") else {
        fail("\(name) 应包含七章正文和末尾的 Cyberpunk 2027 特别篇")
    }
    let body = String(text[..<special.range.lowerBound])
    try body.write(to: target.appendingPathComponent(name), atomically: true, encoding: .utf8)

    // 合并所有语言的引用，保留正文与特别篇共用的媒体，包括文件名带空格的 HTML 插图。
    for match in body.matches(of: #/(?:images|cyberpunk2027)\/(?:[\w -]+\/)*[^/"'()<>\r\n]+\.(?:jpg|jpeg|gif|png|webp|svg)/#) {
        media.insert(String(match.output))
    }
    for match in body.matches(of: #/\[!MONOLOGUE\]\s+([\w -]+\.mp4)/#) {
        media.insert("cyberpunk2027/videos/\(match.output.1)")
    }
}

for path in media.sorted() {
    let destination = target.appendingPathComponent(path)
    try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
    try fm.copyItem(at: source.appendingPathComponent(path), to: destination)
}
print("指南已排除 Cyberpunk 2027 特别篇，保留 \(guides.count) 份手册和 \(media.count) 个媒体文件。")
