import Foundation

// 只向新建的暂存目录复制文件，不改动源码或 SwiftPM 缓存。
func fail(_ message: String) -> Never {
    fputs("指南打包失败：\(message)\n", stderr)
    exit(1)
}

guard CommandLine.arguments.count == 4, let enabled = Bool(CommandLine.arguments[3]) else {
    fail("用法：package-guide.swift <源 Help 目录> <新 Help 目录> <true|false>")
}
let source = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let target = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
let fm = FileManager.default
let pack = "cyberpunk2027"

func stageGuide() throws {
    let entries = try fm.contentsOfDirectory(atPath: source.path)
    let guides = entries.filter { $0.hasPrefix("help.") && $0.hasSuffix(".md") }
    guard guides.contains("help.md") else { fail("缺少备用手册 help.md") }
    let includeSpecial = enabled && entries.contains(pack)
    var files = guides
    if includeSpecial {
        let directory = source.appendingPathComponent(pack)
        for guide in guides {
            let name = "special" + guide.dropFirst("help".count)
            guard let text = try? String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8),
                  text.hasPrefix("## ") else { fail("特别篇正文缺失或无效：\(name)") }
            files.append("\(pack)/\(name)")
        }
        // 清单也包括由 Swift 卡片直接加载、没有出现在 Markdown 链接中的素材。
        guard let manifest = try? String(contentsOf: directory.appendingPathComponent("media.txt"), encoding: .utf8),
              !manifest.isEmpty else { fail("缺少特别篇素材清单 \(pack)/media.txt") }
        let media = Set(manifest.split(whereSeparator: \.isNewline).map(String.init))
        guard !media.isEmpty else { fail("特别篇素材清单为空") }
        for path in media.sorted() {
            guard !path.hasPrefix("/"), !path.split(separator: "/").contains(".."),
                  let info = try? directory.appendingPathComponent(path).resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  info.isRegularFile == true, (info.fileSize ?? 0) > 0 else {
                fail("特别篇素材缺失或无效：\(path)")
            }
            files.append("\(pack)/\(path)")
        }
    }

    try fm.createDirectory(at: target, withIntermediateDirectories: false)
    try fm.copyItem(at: source.appendingPathComponent("images"), to: target.appendingPathComponent("images"))
    for path in files {
        let destination = target.appendingPathComponent(path)
        try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.copyItem(at: source.appendingPathComponent(path), to: destination)
    }
    print("指南：\(guides.count) 份手册，\(includeSpecial ? "已包含" : "未包含")特别篇。")
}

do {
    try stageGuide()
} catch {
    fail(error.localizedDescription)
}
