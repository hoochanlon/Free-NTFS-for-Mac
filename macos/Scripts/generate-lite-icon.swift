import AppKit
import CoreImage
import ImageIO

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    fputs("Usage: generate-lite-icon.swift <source.icns> <output.iconset>\n", stderr)
    exit(2)
}

let sourceURL = URL(fileURLWithPath: arguments[1])
let iconsetURL = URL(fileURLWithPath: arguments[2], isDirectory: true)
let canvasSize = 1024

guard let source = NSImage(contentsOf: sourceURL),
      let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: canvasSize,
        pixelsHigh: canvasSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
      ),
      let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else {
    fputs("Unable to load the source app icon.\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = graphics
graphics.imageInterpolation = .high
NSColor.clear.set()
NSRect(x: 0, y: 0, width: canvasSize, height: canvasSize).fill()
source.draw(
    in: NSRect(x: 0, y: 0, width: canvasSize, height: canvasSize),
    from: .zero,
    operation: .sourceOver,
    fraction: 1
)
graphics.flushGraphics()
NSGraphicsContext.restoreGraphicsState()

guard let sourceCGImage = bitmap.cgImage,
      let hueFilter = CIFilter(name: "CIHueAdjust") else {
    fputs("Unable to rasterize the source app icon.\n", stderr)
    exit(1)
}
hueFilter.setValue(CIImage(cgImage: sourceCGImage), forKey: kCIInputImageKey)
// Rotate the brand red into a cool teal-blue for the Lite edition.
hueFilter.setValue(Float(3.28), forKey: "inputAngle")
guard let filtered = hueFilter.outputImage,
      let filteredCGImage = CIContext().createCGImage(filtered, from: filtered.extent) else {
    fputs("Unable to recolor the Lite app icon.\n", stderr)
    exit(1)
}

let entries: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)
]

try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
for (name, size) in entries {
    guard let context = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fputs("Unable to create the \(size)px icon representation.\n", stderr)
        exit(1)
    }
    context.interpolationQuality = .high
    context.draw(filteredCGImage, in: CGRect(x: 0, y: 0, width: size, height: size))
    guard let resized = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(
            iconsetURL.appendingPathComponent(name) as CFURL,
            "public.png" as CFString,
            1,
            nil
          ) else {
        fputs("Unable to write \(name).\n", stderr)
        exit(1)
    }
    CGImageDestinationAddImage(destination, resized, nil)
    guard CGImageDestinationFinalize(destination) else {
        fputs("Unable to finish writing \(name).\n", stderr)
        exit(1)
    }
}
