import SwiftUI
import AppKit

/// 表头、正文共用列宽；短列先按内容收紧，长列按各自剩余的文字宽度分配空间。
enum HelpTableColumns {
    static let minimum: CGFloat = 72

    static func widths(ideal: [CGFloat], available: CGFloat) -> [CGFloat] {
        guard !ideal.isEmpty else { return [] }
        let count = CGFloat(ideal.count)
        let natural = ideal.map { max(minimum, ceil($0)) }
        let total = natural.reduce(0, +)
        let width = available.isFinite ? max(available, count * minimum) : total
        // 先给每列保留一段可读宽度，避免一条特别长的说明挤扁其他列。
        let allowance = max(minimum, width / count * 0.8)
        let base = natural.map { min($0, allowance) }
        let reserved = base.reduce(0, +)
        var edge: CGFloat = 0
        return natural.indices.map { column in
            let start = edge.rounded()
            if total <= width {
                edge += width * natural[column] / total
            } else {
                let share = (natural[column] - base[column]) / (total - reserved)
                edge += base[column] + (width - reserved) * share
            }
            // 按列边界取整，避免累计误差导致最后一列溢出。
            return (column == natural.count - 1 ? width : edge.rounded()) - start
        }
    }
}

/// 用未换行的内容估算列宽，再用最终列宽测量每行高度。
struct HelpTableLayout: Layout {
    let columnCount: Int
    var minimumWidth: CGFloat { CGFloat(columnCount) * HelpTableColumns.minimum }

    struct Cache {
        let ideal: [CGFloat]
        var width: CGFloat?
        var frames: [CGRect] = []
    }

    func makeCache(subviews: Subviews) -> Cache {
        var ideal = Array(repeating: CGFloat.zero, count: columnCount)
        for index in subviews.indices {
            let column = index % columnCount
            let width = subviews[index].sizeThatFits(.unspecified).width
            ideal[column] = max(ideal[column], width)
        }
        return Cache(ideal: ideal)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let width = proposal.width ?? cache.ideal.reduce(0, +)
        let frames = cellFrames(width: width, subviews: subviews, cache: &cache)
        return CGSize(width: frames.last?.maxX ?? 0, height: frames.last?.maxY ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let frames = cellFrames(width: bounds.width, subviews: subviews, cache: &cache)
        for (cell, frame) in zip(subviews, frames) {
            cell.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                anchor: .topLeading, proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func cellFrames(width: CGFloat, subviews: Subviews, cache: inout Cache) -> [CGRect] {
        if cache.width == width { return cache.frames }
        let widths = HelpTableColumns.widths(ideal: cache.ideal, available: width)
        var frames: [CGRect] = []
        var y: CGFloat = 0
        for start in stride(from: 0, to: subviews.count, by: columnCount) {
            var height: CGFloat = 0
            for column in widths.indices {
                let proposal = ProposedViewSize(width: widths[column], height: nil)
                height = max(height, ceil(subviews[start + column].sizeThatFits(proposal).height))
            }
            var x: CGFloat = 0
            for width in widths {
                frames.append(CGRect(x: x, y: y, width: width, height: height))
                x += width
            }
            y += height
        }
        cache.width = width
        cache.frames = frames
        return frames
    }
}

/// 测量时使用独立的文本容器，避免 SwiftUI 试探列宽时改变屏幕上的换行位置。
final class HelpTableTextMeasurement {
    private let storage: NSTextStorage
    private let layout = NSLayoutManager()
    private let container = NSTextContainer(size: NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
    let idealWidth: CGFloat

    init(_ text: NSAttributedString, delegate: NSLayoutManagerDelegate? = nil) {
        storage = NSTextStorage(attributedString: text)
        container.lineFragmentPadding = 0
        layout.delegate = delegate
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        layout.ensureLayout(for: container)
        idealWidth = ceil(layout.usedRect(for: container).width)
    }

    func horizontalOffset(at character: Int) -> CGFloat {
        let glyph = layout.glyphIndexForCharacter(at: character)
        return layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minX + layout.location(forGlyphAt: glyph).x
    }

    /// 只取自然排版的首行范围，用来判断哪些断点会让链接挤在标签后面。
    func firstLineLength(width: CGFloat) -> Int {
        if width >= idealWidth { return storage.length }
        if container.containerSize.width != width {
            container.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        }
        var glyphs = NSRange()
        _ = layout.lineFragmentRect(forGlyphAt: 0, effectiveRange: &glyphs)
        return layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil).length
    }

    func fitsInTwoLines(width: CGFloat) -> Bool {
        _ = size(for: width, minimumHeight: 0)
        var lines = 0
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, _, _ in
            lines += 1
        }
        return lines == 2
    }

    func size(for width: CGFloat?, minimumHeight: CGFloat) -> CGSize {
        let width = width.flatMap { $0.isFinite ? $0 : nil } ?? idealWidth
        container.containerSize = NSSize(width: max(1, width), height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
        return CGSize(width: max(0, width), height: max(minimumHeight, ceil(layout.usedRect(for: container).maxY)))
    }
}
