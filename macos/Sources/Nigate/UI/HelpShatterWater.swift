import AppKit

/// 终幕的液面、折射和气泡都用同一时刻的水位，坐标沿用翻转后的 TextKit 画布。
struct HelpShatterWater {
    let bounds: CGRect
    let time: CGFloat

    init(bounds: CGRect, progress: CGFloat) {
        self.bounds = bounds
        time = progress * CGFloat(HelpShatterFrame.DissolveTiming.total) / 30
    }

    private func smooth(_ value: CGFloat) -> CGFloat {
        let t = min(1, max(0, value))
        return t * t * (3 - 2 * t)
    }

    private func ramp(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
        smooth((time - start) / (end - start))
    }

    var thaw: CGFloat { ramp(0.4, 0.9) }

    // 先淹没下行，再漫过上行。最后略微回落，给破泡后的涟漪留出空间。
    private var level: CGFloat {
        bounds.minY + bounds.height * (0.5 - 0.48 * ramp(1.55, 2.27) + 0.115 * ramp(2.6, 3.35))
    }

    private func surface(_ x: CGFloat) -> CGFloat {
        let swell = sin(0.052 * x - 4 * time) + 0.44 * sin(0.12 * x + 3.3 * time)
        return level + 1.65 * swell * (1 - ramp(2.4, 3.3))
    }

    func drawSurface(from seam: [CGPoint], context: CGContext) {
        let opacity = thaw * (1 - ramp(2.6, 3.55))
        guard opacity > 0 else { return }
        // 沿原切口逐段加密。宽度收窄的同时，让每个折角融入同一条连续的波。
        let line = CGMutablePath()
        for (a, b) in zip(seam, seam.dropFirst()) {
            let steps = max(1, Int(abs(b.x - a.x) / 3))
            for i in 0...steps {
                let t = CGFloat(i) / CGFloat(steps)
                let x = a.x + (b.x - a.x) * t
                let y = a.y + (b.y - a.y) * t
                let point = CGPoint(x: x, y: y + (surface(x) - y) * thaw)
                if line.isEmpty { line.move(to: point) } else { line.addLine(to: point) }
            }
        }
        context.saveGState()
        context.setShadow(offset: .zero, blur: 4, color: HelpShatterFrame.blood.cgColor)
        context.setStrokeColor(red: 1, green: 0.26, blue: 0.25, alpha: opacity * 0.68)
        context.setLineWidth(1.8 - thaw)
        context.addPath(line)
        context.strokePath()
        context.setLineDash(phase: time * 22, lengths: [13, 6, 3, 25, 32, 9])
        context.setStrokeColor(red: 1, green: 0.65, blue: 0.56, alpha: opacity * 0.8)
        context.setLineWidth(0.55)
        context.addPath(line)
        context.strokePath()
        context.restoreGState()
    }

    /// 只在进水后截取单行特写的透明度，保留真实字形（包括替代字体和跨行拼接）。
    @MainActor
    func drawInk(in box: CGRect, upper: Bool, radical: CGFloat, context: CGContext, paint: (CGContext) -> Void) {
        let start: CGFloat = upper ? 1.55 : 0.85
        guard time > start else { return paint(context) }
        guard upper || time < 2.3 else { return }
        let scale = min(2, max(1, abs(context.ctm.a)))
        let rect = box.insetBy(dx: -2, dy: -2).integral
        let width = Int(rect.width * scale), height = Int(rect.height * scale)
        guard let mask = Self.bitmap(width: width, height: height), let data = mask.data else { return }
        mask.translateBy(x: 0, y: CGFloat(height))
        mask.scaleBy(x: scale, y: -scale)
        mask.translateBy(x: -rect.minX, y: -rect.minY)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: mask, flipped: true)
        paint(mask)
        NSGraphicsContext.restoreGraphicsState()

        let ink = Ink(rect: rect, scale: scale, width: width, height: height,
                      rgba: UnsafeRawBufferPointer(start: data, count: height * width * 4))
        withExtendedLifetime(mask) {
            let edge = radical > 0 ? box.minX + radical : nil
            if time < (upper ? 3.2 : 2.3) {
                drawCurrent(ink, age: time - start, upper: upper, radicalEdge: edge, context: context)
            }
            if upper, time > 2.48 {
                drawBubbles(from: ink, box: box, radical: radical, context: context)
            }
        }
    }

    private static func bitmap(width: Int, height: Int) -> CGContext? {
        guard width > 0, height > 0 else { return nil }
        let bitmap = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                               bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        bitmap?.clear(CGRect(x: 0, y: 0, width: width, height: height))
        return bitmap
    }

    // 从水流中的位置反查字形。长波拖动笔画，短波把边缘卷成细丝；水面以上仍是原字。
    private func drawCurrent(_ ink: Ink, age: CGFloat, upper: Bool, radicalEdge: CGFloat?, context: CGContext) {
        let area = ink.rect.insetBy(dx: -34, dy: -25).intersection(bounds).integral
        guard !area.isEmpty else { return }
        // 长译文和溶散后的墨雾以点为单位插值，限制每帧逐像素运算量。
        let scale = age > 0.85 || area.width * area.height > 20_000 ? 1 : ink.scale
        let width = Int(area.width * scale), height = Int(area.height * scale)
        guard let bitmap = Self.bitmap(width: width, height: height), let data = bitmap.data else { return }
        let pixels = UnsafeMutableRawBufferPointer(start: data, count: width * height * 4)
        let fade = 1 - smooth((age - 0.65) / (upper ? 1 : 0.8))
        let dissolve = smooth((age - 0.08) / (upper ? 0.95 : 0.78))
        let drift = smooth(age / 1.45)
        let release = ramp(2.48, 2.72)
        for i in 0..<width {
            let x = area.minX + (CGFloat(i) + 0.5) / scale
            let line = min(surface(x), bounds.minY + bounds.height * 0.02 + max(0, 2.27 - time) * bounds.height)
            let curl = sin(x * 0.11 + time * 2.4)
            let fall = sin(x * 0.27 - time * 3.7)
            for j in 0..<height {
                let y = area.minY + (CGFloat(j) + 0.5) / scale
                let wet = smooth((y - line + 1) / 5)
                let pool = sin(y * 0.21 + curl * 1.6 - 3.1 * time)
                let wisp = sin(x * 0.33 + y * 0.47 + 2 * pool + 1.4 * fall)
                let wave = sin(y * 0.1 + 1.3 * curl + time * 2.6)
                let pull = wet * drift
                let dx = pull * (16 * wave + 8 * pool + 4 * wisp)
                let dy = pull * (7 * curl + 5 * fall + 2 * pool + (upper ? 10 : -6))
                let sourceX = x - dx
                var alpha = ink.alpha(sourceX, y - dy)
                // 保留「氵」原本的三个笔画，其他部分不得从它的取样区拉出重影。
                let dot = radicalEdge.map { sourceX < $0 } ?? false
                if dot { alpha = 0 }
                if alpha > 0 {
                    let mix = wet * dissolve
                    let holes = smooth(2.2 * mix + 0.42 * wisp + 0.36 * pool - 0.88)
                    alpha *= (1 - 0.87 * holes) * (1 - 0.33 * mix) * fade
                }
                if let edge = radicalEdge, x < edge, release < 1 {
                    alpha = max(alpha, ink.alpha(x, y) * (1 - release))
                }
                guard alpha > 0 else { continue }
                let p = (j * width + i) * 4
                let a = UInt8(alpha)
                pixels[p] = a
                pixels[p + 1] = UInt8(alpha * 0.105)
                pixels[p + 2] = UInt8(alpha * 0.125)
                pixels[p + 3] = a
            }
        }
        guard let image = bitmap.makeImage() else { return }
        context.saveGState()
        context.translateBy(x: area.minX, y: area.maxY)
        context.scaleBy(x: 1, y: -1)
        if dissolve > 0 {
            context.setShadow(offset: .zero, blur: 8 * dissolve, color: HelpShatterFrame.blood.cgColor)
        }
        context.draw(image, in: CGRect(origin: .zero, size: area.size))
        context.restoreGState()
    }

    private func drawBubbles(from ink: Ink, box: CGRect, radical: CGFloat, context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setShadow(offset: .zero, blur: 3, color: HelpShatterFrame.blood.cgColor)
        for i in 0..<3 {
            let pop: CGFloat = [2.87, 3.1, 3.37][i]
            let last = i == 2
            let end = last ? 3.9 : pop + 0.3
            guard time < end else { continue }
            // 「泡」取三点水，其余译文从上行左、中、右三个位置寻找最近的实心笔画。
            let fx: CGFloat = [0.24, 0.5, 0.76][i]
            let fy: CGFloat = [0.18, 0.45, 0.77][i]
            let target = CGPoint(x: box.minX + (radical > 0 ? radical * 0.55 : box.width * fx),
                                 y: box.minY + box.height * fy)
            let point = ink.stroke(near: target)
            let form = ramp(2.48, 2.7)
            let rise = ramp(2.64, pop)
            let drift: CGFloat = [9, -8, 18][i]
            let x = point.x + drift * rise + 3 * sin(2 * .pi * rise)
            let y = point.y + (surface(x) - point.y) * rise
            if time < pop {
                let size: CGFloat = [2.5, 3.6, 5.2][i]
                let radius = size * (0.55 + 0.45 * form + 0.22 * ramp(pop - 0.06, pop))
                let bubble = CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)
                context.setFillColor(red: 1, green: 0.1, blue: 0.13, alpha: form * (1 - ramp(2.61, 2.81)))
                context.fillEllipse(in: bubble)
                context.setStrokeColor(red: 1, green: 0.4, blue: 0.38, alpha: 0.8 * form)
                context.setLineWidth(0.8)
                context.strokeEllipse(in: bubble)
                context.setStrokeColor(red: 1, green: 0.85, blue: 0.75, alpha: form)
                context.addArc(center: CGPoint(x: x, y: y), radius: radius * 0.7,
                               startAngle: 1.07 * .pi, endAngle: 1.5 * .pi, clockwise: false)
                context.strokePath()
            } else {
                let t = (time - pop) / (end - pop)
                let radius = 3 + (last ? 96 : 25) * t * (2 - t)
                let depth = 0.7 + radius * 0.065
                context.setStrokeColor(red: 1, green: 0.37, blue: 0.31, alpha: 0.85 * (1 - smooth(t)))
                context.setLineWidth(0.9 - 0.45 * t)
                context.strokeEllipse(in: CGRect(x: x - radius, y: y - depth, width: 2 * radius, height: 2 * depth))
            }
        }
    }

    private struct Ink {
        let rect: CGRect
        let scale: CGFloat
        let width, height: Int
        let rgba: UnsafeRawBufferPointer

        func stroke(near point: CGPoint) -> CGPoint {
            var closest = point
            var distance = CGFloat.infinity
            let radius = Int(rect.height / 2)
            for dy in -radius...radius {
                for dx in -radius...radius {
                    let d = CGFloat(dx * dx + dy * dy)
                    guard d < distance else { continue }
                    let p = CGPoint(x: point.x + CGFloat(dx), y: point.y + CGFloat(dy))
                    if alpha(p.x, p.y) > 128 {
                        closest = p
                        distance = d
                    }
                }
            }
            return closest
        }

        // 双线性取样，让移动不到一个像素的细笔画也能连续弯折。
        func alpha(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
            let u = (x - rect.minX) * scale - 0.5
            let v = (y - rect.minY) * scale - 0.5
            guard u >= 0, v >= 0, u < CGFloat(width - 1), v < CGFloat(height - 1) else { return 0 }
            let i = Int(u), j = Int(v), a = u - CGFloat(i), b = v - CGFloat(j)
            let p = (j * width + i) * 4 + 3, q = p + width * 4
            let top = CGFloat(rgba[p]) * (1 - a) + CGFloat(rgba[p + 4]) * a
            let bottom = CGFloat(rgba[q]) * (1 - a) + CGFloat(rgba[q + 4]) * a
            return top * (1 - b) + bottom * b
        }
    }
}
