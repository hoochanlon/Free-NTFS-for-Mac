import AppKit
import SwiftUI

/// 空色带保留原图。全读写和删除从白色过渡到活动色，其余挂载组合保留原来的分色和明暗呼吸。
struct TrayIconSignal: Equatable {
    enum Band: Hashable {
        case white, green, orange, gray, red

        var color: NSColor {
            switch self {
            case .white: .white
            case .green: .systemGreen
            case .orange: .systemOrange
            case .gray: .systemGray
            case .red: .systemRed
            }
        }
    }

    let bands: [Band]
    let pulsing: Set<Band>

    init(devices: [NTFSDevice], activity: DeviceFleetStatus.ActivitySnapshot,
         enabled: Bool, reduceMotion: Bool) {
        guard enabled, !devices.isEmpty else {
            bands = []
            pulsing = []
            return
        }

        let activeDevices = devices.filter { activity.hasGeneralActivityOnVolumeOrDisk($0) }
        let fleet = DeviceFleetStatus(devices: devices)
        if devices.contains(where: { activity.kind(for: $0) == .deleting }) {
            bands = activeDevices.isEmpty ? [.red] : [.green, .red]
            pulsing = reduceMotion ? [] : Set(bands)
        } else if fleet == .allReadWrite {
            bands = activeDevices.isEmpty ? [.white] : [.green]
            pulsing = reduceMotion || activeDevices.isEmpty ? [] : [.green]
        } else {
            bands = fleet.tones.map { tone in
                switch tone {
                case .readWrite: .green
                case .readOnly: .orange
                case .unmounted: .gray
                }
            }
            pulsing = reduceMotion ? [] : Set(activeDevices.map { $0.isReadOnly ? Band.orange : .green })
        }
    }

    // 减少动态效果时不叠加动画，直接显示活动色，避免删除和空闲看起来一样。
    var pulsesFromWhite: Bool {
        !pulsing.isEmpty && (bands == [.green] || bands.contains(.red))
    }

    func color(for band: Band, shade: Bool) -> NSColor? {
        guard pulsing.contains(band) else { return shade ? nil : band.color }
        if pulsesFromWhite { return shade ? band.color : .white }
        return shade ? .black : band.color
    }
}

/// 只覆盖活动色带，不改变状态栏按钮的点击区域。
final class TrayPulseShade: NSImageView {
    static let animationKey = "Nigate.trayPulse"

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func start(fromWhite: Bool = false) {
        wantsLayer = true
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 0
        pulse.toValue = fromWhite ? 1.0 : 0.55
        pulse.duration = 0.6
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        layer?.add(pulse, forKey: Self.animationKey)
    }
}

enum TrayIconLayout {
    static let size = CGSize(width: 22, height: 22)

    // 只放大画布内的图案。底图、活动色带和进度环共用同一个缩放中心。
    static let transform: CGAffineTransform = {
        let zoom: CGFloat = 1.06
        return CGAffineTransform(translationX: size.width / 2, y: size.height / 2)
            .scaledBy(x: zoom, y: zoom)
            .translatedBy(x: -size.width / 2, y: -size.height / 2)
    }()
}

@MainActor
enum TrayOperationArtwork {
    // AppIcon-white 的白点在 22 pt 原图上的中心（左下为原点），与底图一起缩放后约为 (7.21, 7.21)。
    static let center = CGPoint(x: 7.425, y: 7.425)
    private static let radius: CGFloat = 3.9
    private static let sweep: CGFloat = 132
    private static let tailSteps = 8

    // 操作色不跟随系统强调色，避免重命名、修复等操作与挂载状态混淆。
    static func color(for action: DeviceAction) -> NSColor {
        let badge: Color = switch action {
        case .restore: Palette.warning
        case .mount: Palette.success
        case .unmount: FleetStatusDot.unmounted
        case .format: Color(.sRGB, red: 0, green: 120.0 / 255, blue: 212.0 / 255) // Windows 蓝 #0078D4
        case .eject: Color(.sRGB, red: 0.57, green: 0.74, blue: 0.95) // 光碟银蓝
        case .repair: Color(.sRGB, red: 1, green: 0.85, blue: 0.08) // 金黄
        case .rename: Color(.sRGB, red: 0.65, green: 0.35, blue: 1) // 紫色
        }
        let color = NSColor(badge)
        return color.usingColorSpace(.sRGB) ?? color
    }

    static func image(
        over base: NSImage, angle: CGFloat, actions: Set<DeviceAction>, failed: Bool
    ) -> NSImage {
        // 固定在 2× sRGB 画布上合成，避免细弧线在低分辨率的焦点缓存中混色。
        let size = TrayIconLayout.size
        let scale: CGFloat = 2
        guard failed || !actions.isEmpty, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return base }
        context.scaleBy(x: scale, y: scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        defer { NSGraphicsContext.restoreGraphicsState() }
        base.draw(in: CGRect(origin: .zero, size: size))
        // 底图已放大，只对进度弧应用相同的变换。
        context.concatenate(TrayIconLayout.transform)
        if failed {
            drawFailure(angle: angle)
        } else if actions.count > 1 {
            drawRainbow(angle: angle)
        } else if let action = actions.first {
            drawProgress(angle: angle, action: action, in: context)
        }
        guard let frame = context.makeImage() else { return base }
        let image = NSImage(cgImage: frame, size: size)
        image.accessibilityDescription = base.accessibilityDescription
        return image
    }

    private static let rainbow = (0..<36).map {
        NSColor(hue: CGFloat($0) / 36, saturation: 0.9, brightness: 1, alpha: 1)
    }

    private static func drawRainbow(angle: CGFloat) {
        // 色相沿整圈渐变，小弧略微重叠以消除抗锯齿接缝。静止时也能看到全部颜色。
        let step = 360 / CGFloat(rainbow.count)
        for (index, color) in rainbow.enumerated() {
            let start = CGFloat(index) * step - angle
            let arc = NSBezierPath()
            arc.lineWidth = 3.2
            arc.appendArc(withCenter: center, radius: radius, startAngle: start, endAngle: start + step * 1.6)
            color.setStroke()
            arc.stroke()
        }
    }

    private static func drawFailure(angle: CGFloat) {
        let arc = NSBezierPath()
        arc.lineWidth = 3.2
        arc.lineCapStyle = .round
        arc.appendArc(withCenter: center, radius: radius, startAngle: -angle, endAngle: -angle - sweep)
        NSColor.systemRed.setStroke()
        arc.stroke()
    }

    // 光碟的低饱和反光，区别于多种操作并行时的彩虹环。
    private static let discGradient = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: [
            NSColor(srgbRed: 0.50, green: 0.90, blue: 0.84, alpha: 1).cgColor,
            NSColor(srgbRed: 0.89, green: 0.95, blue: 1, alpha: 1).cgColor,
            color(for: .eject).cgColor,
            NSColor(srgbRed: 0.78, green: 0.65, blue: 0.98, alpha: 1).cgColor
        ] as CFArray, locations: nil
    )

    private static func point(at angle: CGFloat) -> CGPoint {
        let radians = -angle * .pi / 180
        return CGPoint(x: center.x + radius * cos(radians), y: center.y + radius * sin(radians))
    }

    private static func drawProgress(angle: CGFloat, action: DeviceAction, in context: CGContext) {
        let tip = point(at: angle)
        if action == .eject, let discGradient {
            // 仅给渐隐的弧线着色，不影响底图和白色亮点。
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            drawTail(angle: angle, stroke: .white)
            context.setBlendMode(.sourceIn)
            context.drawLinearGradient(discGradient, start: tip, end: point(at: angle + sweep),
                                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            context.endTransparencyLayer()
        } else {
            drawTail(angle: angle, stroke: color(for: action))
        }
        NSColor.white.setFill()
        NSBezierPath(ovalIn: CGRect(x: tip.x - 1.25, y: tip.y - 1.25, width: 2.5, height: 2.5)).fill()
    }

    private static func drawTail(angle: CGFloat, stroke: NSColor) {
        let slice = sweep / CGFloat(tailSteps)
        for i in (0..<tailSteps).reversed() {
            let t = CGFloat(i) / CGFloat(tailSteps - 1)
            let start = -angle - slice * CGFloat(i)
            let arc = NSBezierPath()
            arc.lineWidth = 3.4 - t * 1.4
            arc.lineCapStyle = .round
            arc.appendArc(withCenter: center, radius: radius, startAngle: start, endAngle: start - slice * 1.35)
            stroke.withAlphaComponent(1 - t * 0.82).setStroke()
            arc.stroke()
        }
    }
}
