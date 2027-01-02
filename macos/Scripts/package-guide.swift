import Foundation

// 只向新建的暂存目录复制文件，不改动源码或 SwiftPM 缓存。
func fail(_ message: String) -> Never {
    fputs("指南打包失败：\(message)\n", stderr)
    exit(1)
}

let args = CommandLine.arguments
let usage = "用法：package-guide.swift <源 Help 目录> <新 Help 目录> <true|false|bundled|disabled|download 输出目录 版本>"
guard args.count >= 4 else { fail(usage) }
let source = URL(fileURLWithPath: args[1], isDirectory: true)
let target = URL(fileURLWithPath: args[2], isDirectory: true)
let fm = FileManager.default
let pack = "cyberpunk2027"
let directory = source.appendingPathComponent(pack, isDirectory: false)
let mode: String
switch (args[3], args.count) {
case ("true", 4), ("bundled", 4): mode = "bundled"
case ("false", 4), ("disabled", 4): mode = "disabled"
case ("download", 6):
    mode = "download"
    let parts = args[5].split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 3, parts.allSatisfy({ part in
        guard let n = Int(part) else { return false }
        return n >= 0 && String(n) == part
    }) else { fail("特别篇版本必须是规范的三段数字，例如 1.0.0") }
default: fail(usage)
}

// 逐级检查，不能通过清单里的目录链接读到特别篇以外的文件。
func checkedPath(_ path: String, in root: URL, isDirectory: Bool = false) throws -> URL {
    let parts = path.split(separator: "/", omittingEmptySubsequences: false)
    var url = root
    for (index, part) in parts.enumerated() {
        guard !part.isEmpty, !part.hasPrefix("."), part != "__MACOSX",
              !part.contains("\\"), !part.contains(":"), !part.contains(where: \.isNewline),
              !part.contains("\0") else { fail("无效的指南资源路径：\(path)") }
        url.appendPathComponent(String(part), isDirectory: false)
        let needsDirectory = isDirectory || index < parts.count - 1
        guard let info = try? url.resourceValues(forKeys: [.isSymbolicLinkKey, .isHiddenKey, .isDirectoryKey,
                                                          .isRegularFileKey, .fileSizeKey]),
              info.isSymbolicLink == false, info.isHidden != true,
              needsDirectory ? info.isDirectory == true : (info.isRegularFile == true && (info.fileSize ?? 0) > 0)
        else { fail("指南资源缺失或无效：\(path)") }
    }
    return url
}

// 内置版和下载包共用同一份白名单。只收录与常规手册对应的正文及清单声明的素材。
func specialFiles(for guides: [String]) throws -> [String] {
    _ = try checkedPath(pack, in: source, isDirectory: true)
    let chapters = guides.map { "special" + $0.dropFirst("help".count) }
    for name in chapters {
        let url = try checkedPath(name, in: directory)
        guard let text = try? String(contentsOf: url, encoding: .utf8), text.hasPrefix("## ") else {
            fail("特别篇正文缺失或无效：\(name)")
        }
    }
    // 清单也包括由 Swift 卡片直接加载、没有出现在 Markdown 链接中的素材。
    let list = try checkedPath("media.txt", in: directory)
    let manifest = try String(contentsOf: list, encoding: .utf8)
    let media = Set(manifest.split(whereSeparator: \.isNewline).map(String.init))
    guard !media.isEmpty else { fail("特别篇素材清单为空") }
    for path in media {
        guard path.contains("/"), !path.hasPrefix("\(pack)/") else { fail("素材必须在子目录中：\(path)") }
        _ = try checkedPath(path, in: directory)
    }
    return chapters + media.sorted()
}

func archive(_ files: [String], output: URL, version: String) throws {
    let zip = output.appendingPathComponent("Nigate-Cyberpunk2027-\(version).zip")
    // zipfile 按白名单流式写入，非 ASCII 文件名使用 UTF-8，不遍历目录或附带 Finder 元数据。
    let python = Process()
    python.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    python.currentDirectoryURL = directory
    python.arguments = ["python3", "-I", "-c", """
        import hashlib, json, sys, zipfile
        output, version, *files = sys.argv[1:]
        manifest = {"id": "cyberpunk2027", "version": version, "formatVersion": 1}
        with zipfile.ZipFile(output, 'x', compression=zipfile.ZIP_DEFLATED) as archive:
            for name in files:
                archive.write(name, name)
            archive.writestr('manifest.json', json.dumps(manifest, separators=(',', ':')))
        # 仅随应用分发的离线校验表，不依赖 ZIP 时间戳或压缩参数。
        hashes = {}
        with zipfile.ZipFile(output) as archive:
            for name in archive.namelist():
                digest = hashlib.sha256()
                with archive.open(name) as entry:
                    for chunk in iter(lambda: entry.read(1024 * 1024), b''):
                        digest.update(chunk)
                hashes[name] = digest.hexdigest()
        with open(output + '.hashes.json', 'x') as index:
            json.dump(hashes, index, sort_keys=True)
        """, zip.path, version, "media.txt"] + files
    try python.run()
    python.waitUntilExit()
    guard python.terminationReason == .exit, python.terminationStatus == 0 else {
        fail("无法生成 \(zip.lastPathComponent)")
    }
}

func stageGuide() throws {
    let entries = try fm.contentsOfDirectory(atPath: source.path)
    let guides = entries.filter { $0.hasPrefix("help.") && $0.hasSuffix(".md") }.sorted()
    guard guides.contains("help.md") else { fail("缺少备用手册 help.md") }
    var files = guides
    var status = "未包含"
    if mode != "disabled", entries.contains(pack) {
        let special = try specialFiles(for: guides)
        if mode == "bundled" {
            files += special.map { "\(pack)/\($0)" }
            status = "已包含"
        } else {
            // 下载卡在安装前就需要字标；只从已校验的媒体清单中保留这些 SVG。
            let wordmarks = ["", "-zh-TW", "-ja", "-en"].map { "wordmarks/wordmark-2027\($0).svg" }
            files += special.filter { wordmarks.contains($0) }.map { "\(pack)/\($0)" }
            try archive(special, output: URL(fileURLWithPath: args[4], isDirectory: true), version: args[5])
            status = "已独立打包"
        }
    }

    try fm.createDirectory(at: target, withIntermediateDirectories: false)
    try fm.copyItem(at: source.appendingPathComponent("images"), to: target.appendingPathComponent("images"))
    for path in files {
        let destination = target.appendingPathComponent(path)
        try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.copyItem(at: source.appendingPathComponent(path), to: destination)
    }
    print("指南：\(guides.count) 份手册，\(status)特别篇。")
}

do {
    try stageGuide()
} catch {
    fail(error.localizedDescription)
}
