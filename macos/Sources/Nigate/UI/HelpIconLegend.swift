import AppKit
import SwiftUI

/// 显式标注的图例才替换项目符号，其他包含行内图标的列表照常排版。
struct HelpIconLegend {
    enum Style: String {
        case grid = "<!-- icon-grid -->"
        case status = "<!-- status-legend -->"
    }

    struct Entry: Identifiable {
        let id: Int
        let symbol: HelpInlineText.Symbol
        let label: String
        let detail: String?
    }

    let style: Style
    let entries: [Entry]

    init?(style: Style, items: [HelpListItem]) {
        guard !items.isEmpty else { return nil }
        var entries: [Entry] = []
        for item in items {
            let source = item.text as NSString
            guard case .bullet = item.marker, item.depth == 0,
                  let match = HelpInlineText.symbolToken.firstMatch(
                    in: item.text, options: .anchored, range: NSRange(location: 0, length: source.length)
                  ) else { return nil }
            let symbol = HelpInlineText.Symbol(match, in: source)
            let text = source.substring(from: NSMaxRange(match.range)).trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { return nil }
            switch style {
            case .grid:
                entries.append(Entry(id: item.id, symbol: symbol, label: text, detail: nil))
            case .status:
                guard let separator = text.firstIndex(where: { $0 == ":" || $0 == "：" }) else { return nil }
                let name = text[..<separator].trimmingCharacters(in: .whitespaces)
                let detail = text[text.index(after: separator)...].trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty, !detail.isEmpty else { return nil }
                entries.append(Entry(id: item.id, symbol: symbol, label: name, detail: detail))
            }
        }
        self.style = style
        self.entries = entries
    }
}

struct HelpIconLegendView: View {
    @Environment(\.colorScheme) private var colorScheme
    let legend: HelpIconLegend
    let blockID: Int
    let font: NSFont
    let highlights: (HelpTextPart) -> HelpTextHighlights

    var body: some View {
        switch legend.style {
        case .grid:
            HelpIconGridLayout {
                ForEach(legend.entries) { entry in
                    label(entry)
                        .id(HelpScrollTarget.fragment(blockID, .item(entry.id)))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.03),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        case .status:
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 9) {
                ForEach(legend.entries) { entry in
                    GridRow {
                        label(entry)
                            .fixedSize(horizontal: true, vertical: false)
                            .id(HelpScrollTarget.fragment(blockID, .item(entry.id)))
                        if let detail = entry.detail {
                            HelpMarkdownText(source: detail, font: font, lineSpacing: 4,
                                             reportsIdealWidth: true, highlights: highlights(.cell(entry.id, 1)))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(HelpScrollTarget.fragment(blockID, .cell(entry.id, 1)))
                        }
                    }
                }
            }
        }
    }

    private func label(_ entry: HelpIconLegend.Entry) -> some View {
        let status = legend.style == .status
        let iconSize: CGFloat = status ? 12 : 18
        return HStack(spacing: 8) {
            Group {
                if let name = entry.symbol.name {
                    Image(systemName: name).resizable().scaledToFit()
                        .foregroundStyle(Color(nsColor: entry.symbol.tint ?? .labelColor))
                } else if let image = entry.symbol.image(font: .systemFont(ofSize: iconSize)) {
                    Image(nsImage: image).resizable().scaledToFit()
                }
            }
            .frame(width: iconSize, height: iconSize)
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
            HelpMarkdownText(source: entry.label,
                             font: status ? .systemFont(ofSize: font.pointSize, weight: .medium) : font,
                             reportsIdealWidth: true, highlights: highlights(.item(entry.id)))
        }
    }
}

/// 按最宽的图文组合选列数。优先排成完整的四列或三列，空间不足时退到两列、单列。
private struct HelpIconGridLayout: Layout {
    private let columnGap: CGFloat = 18
    private let rowGap: CGFloat = 13

    func makeCache(subviews: Subviews) -> CGFloat {
        subviews.map { ceil($0.sizeThatFits(.unspecified).width) }.max() ?? 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout CGFloat) -> CGSize {
        arrange(subviews, widest: cache, width: proposal.width)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout CGFloat) {
        _ = arrange(subviews, widest: cache, width: bounds.width, origin: bounds.origin)
    }

    private func arrange(_ subviews: Subviews, widest: CGFloat, width: CGFloat?, origin: CGPoint? = nil) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let preferred = subviews.count.isMultiple(of: 4) ? 4 : min(3, subviews.count)
        func required(_ columns: Int) -> CGFloat {
            widest * CGFloat(columns) + columnGap * CGFloat(columns - 1)
        }
        let available = width.flatMap { $0.isFinite ? max(0, $0) : nil } ?? required(preferred)
        let columns = required(preferred) <= available ? preferred : (required(2) <= available ? 2 : 1)
        let cellWidth = (available - columnGap * CGFloat(columns - 1)) / CGFloat(columns)
        let proposal = ProposedViewSize(width: cellWidth, height: nil)
        var y: CGFloat = 0
        for first in stride(from: 0, to: subviews.count, by: columns) {
            if first > 0 { y += rowGap }
            var rowHeight: CGFloat = 0
            for index in first..<min(first + columns, subviews.count) {
                let cell = subviews[index]
                rowHeight = max(rowHeight, cell.sizeThatFits(proposal).height)
                if let origin {
                    let x = CGFloat(index - first) * (cellWidth + columnGap)
                    cell.place(at: CGPoint(x: origin.x + x, y: origin.y + y), anchor: .topLeading, proposal: proposal)
                }
            }
            y += rowHeight
        }
        return CGSize(width: available, height: y)
    }
}
