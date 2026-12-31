import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 4 else {
    fputs("Usage: generate-dmg-icon.swift <volume-icon.svg> <output.iconset> <staging-directory>\n", stderr)
    exit(2)
}

let sourceURL = URL(fileURLWithPath: arguments[1])
let iconsetURL = URL(fileURLWithPath: arguments[2], isDirectory: true)
guard let icon = NSImage(contentsOf: sourceURL), icon.isValid,
      icon.size.width > 0, icon.size.width == icon.size.height else {
    fputs("Expected a square DMG volume icon: \(sourceURL.path)\n", stderr)
    exit(1)
}

// 每种尺寸都从矢量原图渲染，避免放大已缓存的小图。
icon.cacheMode = .never
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let suffix = scale == 2 ? "@2x" : ""
        let filename = "icon_\(points)x\(points)\(suffix).png"
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else {
            fputs("Unable to create \(filename).\n", stderr)
            exit(1)
        }
        bitmap.size = NSSize(width: points, height: points)
        guard let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else {
            fputs("Unable to render \(filename).\n", stderr)
            exit(1)
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        icon.draw(in: NSRect(origin: .zero, size: bitmap.size), from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()

        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            fputs("Unable to encode \(filename).\n", stderr)
            exit(1)
        }
        try png.write(to: iconsetURL.appendingPathComponent(filename))
    }
}

// 挂载点若先被当作普通目录查询，Finder 读取的是隐藏的 Icon\r 资源分支，
// 而不是 .VolumeIcon.icns。必须对暂存目录设置图标，不能对已挂载的卷调用。
let stagingDirectory = arguments[3]
guard NSWorkspace.shared.setIcon(icon, forFile: stagingDirectory, options: []) else {
    fputs("Unable to set DMG staging directory icon: \(stagingDirectory)\n", stderr)
    exit(1)
}
