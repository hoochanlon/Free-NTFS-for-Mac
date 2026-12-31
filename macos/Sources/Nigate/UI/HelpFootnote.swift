import SwiftUI
import AppKit

/// 脚注只响应点击；搜索提示入口，不抢走查找框的焦点。
struct HelpFootnote: View {
    let title: String
    let groups: [String]
    let titleHighlights: HelpTextHighlights
    let highlights: [HelpTextHighlights]
    var paragraphFont: NSFont? = nil
    @State private var presented = false
    @State private var iconRect: CGRect?

    struct Placement {
        let edge: Edge
        let anchor: CGRect
        let width: CGFloat
        let height: CGFloat
    }

    // 图标和阅读区都在触发视图的坐标系里。目录覆盖在 ScrollView 上，横向仍以正文列为准。
    static func placement(icon: CGRect?, size: CGSize, viewport: CGRect?) -> Placement {
        let anchor = icon ?? CGRect(origin: .zero, size: size)
        let above = viewport.map { anchor.minY - $0.minY } ?? .infinity
        let below = viewport.map { $0.maxY - anchor.maxY } ?? .infinity
        let gap: CGFloat = 20 // 原生浮窗箭头和边框
        let vertical: Edge = above > below ? .top : .bottom
        let height = min(HelpFootnoteContent.maximumHeight, max(1, max(above, below) - gap))
        let maximum = min(HelpFootnoteContent.maximumWidth, max(1, viewport?.width ?? .infinity))
        guard let icon, size.width > 0 else {
            return Placement(edge: vertical, anchor: anchor, width: maximum, height: height)
        }

        // 侧向浮窗以图标为中心，上下两端都要留出边距。优先选择能显示更多正文的方向。
        let centered = 2 * min(icon.midX, size.width - icon.midX)
        let left = icon.minX, right = size.width - icon.maxX
        let sideWidth = min(maximum, max(left, right) - gap)
        let sideHeight = min(HelpFootnoteContent.maximumHeight, 2 * min(above, below) + icon.height - gap)
        let width = min(size.width, maximum, max(maximum / 2, centered))
        if sideWidth * sideHeight > width * height, sideWidth > 0 {
            return Placement(edge: right > left ? .trailing : .leading, anchor: icon,
                             width: sideWidth, height: sideHeight)
        }

        // 只有紧贴角落、侧向高度不足时才把锚点沿同一行向内移，避免正文挤成单字列。
        let x = min(max(icon.midX, width / 2), size.width - width / 2)
        return Placement(edge: vertical, anchor: icon.offsetBy(dx: x - icon.midX, dy: 0),
                         width: width, height: height)
    }

    private var activeGroup: Int? { highlights.firstIndex { $0.current != nil } }

    private func inlineHighlights(_ source: String) -> HelpTextHighlights {
        guard highlights.contains(where: { !$0.ranges.isEmpty }),
              let marker = source.range(of: HelpInlineText.footnoteIcon) else { return titleHighlights }
        var result = titleHighlights
        // 只计算图标前的可见文字和不可断空格，不计入后半句和署名。
        let prefix = String(source[..<marker.lowerBound])
        let icon = NSRange(location: HelpInlineText.searchableString(prefix).length + 1, length: 1)
        result.ranges.append(icon)
        if activeGroup != nil { result.current = icon }
        return result
    }

    @ViewBuilder
    private var trigger: some View {
        if paragraphFont != nil || title.contains(HelpInlineText.footnoteIcon) {
            let isCaption = paragraphFont == nil
            let source = isCaption ? title : title + HelpInlineText.footnoteIcon
            HelpMarkdownText(
                source: source, font: paragraphFont ?? .preferredFont(forTextStyle: .callout),
                color: isCaption ? .secondaryLabelColor : .labelColor,
                lineSpacing: isCaption ? 0 : 5, alignment: isCaption ? .center : .left,
                highlights: inlineHighlights(source),
                onFootnote: { rect in
                    withTransaction(\.disablesAnimations, true) {
                        iconRect = rect
                        presented = true
                    }
                }
            )
        } else {
            captionButton
        }
    }

    private var captionButton: some View {
        let current = titleHighlights.current != nil || activeGroup != nil
        let matched = !titleHighlights.ranges.isEmpty || highlights.contains { !$0.ranges.isEmpty }
        return Button { presented.toggle() } label: {
            HStack(spacing: 4) {
                Text(verbatim: title)
                Image(systemName: "info.circle").accessibilityHidden(true)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background {
                if matched {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(current ? Color.orange.opacity(0.68) : Color.yellow.opacity(0.33))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.link)
        .font(.callout)
    }

    var body: some View {
        trigger
            .background {
                GeometryReader { proxy in
                    // 只在打开时跟踪阅读区，避免滚动时反复更新所有脚注。
                    let viewport = presented ? proxy.bounds(of: .scrollView) : nil
                    let placement = Self.placement(icon: iconRect, size: proxy.size, viewport: viewport)
                    Color.clear
                        .popover(isPresented: $presented, attachmentAnchor: .rect(.rect(placement.anchor)),
                                 arrowEdge: placement.edge) {
                            HelpFootnoteContent(groups: groups, highlights: highlights, activeGroup: activeGroup,
                                                availableWidth: placement.width, availableHeight: placement.height)
                        }
                        .onChange(of: proxy.size) { dismiss() }
                        .onChange(of: viewport) { previous, _ in
                            // 首次取得视口是打开弹窗，后续正文滚动或窗口变化时才关闭。
                            if previous != nil { dismiss() }
                        }
                }
            }
            .onDisappear(perform: dismiss)
    }

    private func dismiss() {
        guard presented else { return }
        withTransaction(\.disablesAnimations, true) { presented = false }
    }
}

struct HelpFootnoteContent: View {
    static let maximumWidth: CGFloat = 408
    static let maximumHeight: CGFloat = 260
    private static let inset: CGFloat = 16
    let groups: [String]
    let highlights: [HelpTextHighlights]
    let activeGroup: Int?
    var availableWidth: CGFloat = Self.maximumWidth
    var availableHeight: CGFloat = Self.maximumHeight

    private var textWidth: CGFloat { max(1, availableWidth - 2 * Self.inset) }

    var body: some View {
        FootnoteLayout(maxWidth: availableWidth, maxHeight: availableHeight) {
            ViewThatFits(in: .vertical) {
                sections.fixedSize(horizontal: false, vertical: true)
                ScrollViewReader { proxy in
                    ScrollView { sections }
                        .onChange(of: activeGroup, initial: true) { _, group in
                            if let group { proxy.scrollTo(group, anchor: .center) }
                        }
                }
            }
        }
        .environment(\.helpSelectionBlock, nil)
    }

    // 浮窗会尝试撑满可用高度。先按最长一行限宽，再用换行后的实际高度决定是否滚动。
    private struct FootnoteLayout: Layout {
        let maxWidth: CGFloat
        let maxHeight: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let content = subviews.first else { return .zero }
            let width = min(maxWidth, ceil(content.sizeThatFits(.unspecified).width))
            let height = content.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
            return CGSize(width: width, height: min(maxHeight, ceil(height)))
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }

    private var sections: some View {
        VStack(spacing: 9) {
            ForEach(groups.indices, id: \.self) { i in
                if i > 0 { Divider().frame(maxWidth: 96) }
                HelpMarkdownText(
                    source: groups[i], font: .preferredFont(forTextStyle: .callout),
                    lineSpacing: 2, paragraphSpacing: 4, alignment: .center, balancedWrapWidth: textWidth,
                    reportsIdealWidth: true, allowsSelection: false, underlinesLinks: false, highlights: highlights[i]
                )
                .id(i)
            }
        }
        // 留白属于正文，滚动视口铺满浮窗，避免滚动条压住最后一列文字。
        .padding(Self.inset)
    }
}
