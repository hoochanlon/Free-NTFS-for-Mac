import AppKit
import CoreImage

let arguments = CommandLine.arguments
guard arguments.count == 8,
      let leftX = Int(arguments[4]), let rightX = Int(arguments[5]),
      let topY = Int(arguments[6]), let bottomY = Int(arguments[7]) else {
    fputs("Usage: generate-dmg-background.swift <wallpaper> <overlay.svg> <output.png> <leftX> <rightX> <topY> <bottomY>\n", stderr)
    exit(2)
}

guard let wallpaper = NSImage(contentsOfFile: arguments[1]),
      let overlay = NSImage(contentsOfFile: arguments[2]),
      wallpaper.size.width > 0, wallpaper.size.height > 0 else {
    fputs("Unable to load DMG wallpaper or overlay: \(arguments[1]), \(arguments[2])\n", stderr)
    exit(1)
}

// 以箭头图层的画布为准，壁纸等比铺满，超出部分从两侧或上下对称裁切。
let canvas = NSRect(origin: .zero, size: overlay.size)
let scale = max(canvas.width / wallpaper.size.width, canvas.height / wallpaper.size.height)
let width = wallpaper.size.width * scale
let height = wallpaper.size.height * scale
let frame = NSRect(x: canvas.midX - width / 2, y: canvas.midY - height / 2,
                   width: width, height: height)

guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(canvas.width), pixelsHigh: Int(canvas.height),
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
), let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else {
    fputs("Unable to create DMG background canvas.\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = graphics
graphics.imageInterpolation = .high
wallpaper.draw(in: frame, from: .zero, operation: .copy, fraction: 1)

// Finder 自行绘制文件名，只在插画壁纸的文字区域加浅色磨砂底衬。
if URL(fileURLWithPath: arguments[1]).lastPathComponent == "心欲吶喊.jpg" {
    let context = graphics.cgContext
    context.saveGState()
    // 96 点图标、12 点文字时，文件名中心比图标中心低 64 点。Finder 的 Y 轴向下。
    let labelOffset: CGFloat = 64
    let labels = CGMutablePath()
    for x in [leftX, rightX] {
        for (y, labelWidth) in [(topY, 108), (bottomY, 176)] {
            let centerY = canvas.height - CGFloat(y) - labelOffset
            let rect = NSRect(x: CGFloat(x - labelWidth / 2), y: centerY - 12,
                              width: CGFloat(labelWidth), height: 24)
            labels.addRoundedRect(in: rect, cornerWidth: 8, cornerHeight: 8)
        }
    }
    context.addPath(labels)
    context.clip()
    if let snapshot = context.makeImage() {
        let blurred = CIImage(cgImage: snapshot).clampedToExtent().applyingGaussianBlur(sigma: 5)
        if let image = CIContext().createCGImage(blurred, from: canvas) {
            context.draw(image, in: canvas)
        }
    }
    context.setBlendMode(.normal)
    context.setFillColor(gray: 1, alpha: 0.76)
    context.fill(canvas)
    context.restoreGState()
}

overlay.draw(in: canvas, from: .zero, operation: .sourceOver, fraction: 1)
NSGraphicsContext.restoreGraphicsState()

guard let png = bitmap.representation(using: .png, properties: [:]) else {
    fputs("Unable to encode DMG background.\n", stderr)
    exit(1)
}
try png.write(to: URL(fileURLWithPath: arguments[3]))
