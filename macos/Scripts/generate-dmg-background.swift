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

// 只延展纯壁纸，不把箭头和文件名底衬带到安装区外。
guard let snapshot = graphics.cgContext.makeImage() else {
    fputs("Unable to capture DMG wallpaper.\n", stderr)
    exit(1)
}
let background = CIImage(cgImage: snapshot).clampedToExtent()
let ciContext = CIContext()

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
    if let image = ciContext.createCGImage(background.applyingGaussianBlur(sigma: 5), from: canvas) {
        context.draw(image, in: canvas)
    }
    context.setBlendMode(.normal)
    context.setFillColor(gray: 1, alpha: 0.76)
    context.fill(canvas)
    context.restoreGState()
}

overlay.draw(in: canvas, from: .zero, operation: .sourceOver, fraction: 1)
NSGraphicsContext.restoreGraphicsState()

// Finder 从左上角显示静态图片。保留原尺寸的安装区，只向右、下扩展到 4K；
// Core Image 的原点在左下方，因此扩展后画布的上沿仍是 canvas.maxY。
let extent = CGRect(x: 0, y: canvas.maxY - 2160, width: 3840, height: 2160)
let zoom = max(extent.width / canvas.width, extent.height / canvas.height)
let backdrop = background.applyingGaussianBlur(sigma: 26).transformed(by:
    CGAffineTransform(translationX: extent.midX - canvas.midX * zoom,
                      y: extent.midY - canvas.midY * zoom).scaledBy(x: zoom, y: zoom)
)

// 先用边缘原色衔接，再过渡到放大的柔焦壁纸，避免长条纹或重复平铺。
func featheredEdge(_ image: CIImage, width: CGFloat) -> CIImage {
    let mask = CIImage(color: .white)
        .cropped(to: canvas.insetBy(dx: -width / 2, dy: -width / 2))
        .applyingGaussianBlur(sigma: width / 5)
    return image.applyingFilter("CISourceInCompositing", parameters: [kCIInputBackgroundImageKey: mask])
}
let softEdge = featheredEdge(background.applyingGaussianBlur(sigma: 10), width: 144)
let surround = featheredEdge(background, width: 12)
    .composited(over: softEdge)
    .composited(over: backdrop)

guard let installation = bitmap.cgImage, let colorSpace = snapshot.colorSpace,
      let png = ciContext.pngRepresentation(
          of: CIImage(cgImage: installation).composited(over: surround).cropped(to: extent),
          format: .RGBA8, colorSpace: colorSpace
      ) else {
    fputs("Unable to encode DMG background.\n", stderr)
    exit(1)
}
try png.write(to: URL(fileURLWithPath: arguments[3]))
