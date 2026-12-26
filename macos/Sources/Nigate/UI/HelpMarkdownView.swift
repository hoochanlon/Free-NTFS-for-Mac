import SwiftUI
import AppKit

enum HelpScrollTarget: Hashable {
    case block(Int)
    case fragment(Int, HelpTextPart)
}

enum HelpScrollSpace {
    static let name = "help-scroll"
}

/// 标题越过阅读线时才改变状态，同一章节内的逐像素滚动不刷新目录。
enum HelpVisibleBlockKey: PreferenceKey {
    struct Candidate: Equatable {
        let headingID: Int
        var passed = false
    }

    static var defaultValue: Candidate? { nil }

    static func heading(_ id: Int, minY: CGFloat) -> Candidate? {
        guard minY.isFinite else { return nil }
        return Candidate(headingID: id, passed: minY <= HelpMarkdownIndex.readingPin)
    }

    static func reduce(value: inout Candidate?, nextValue: () -> Candidate?) {
        // 按正文顺序取最后一个已过线的标题。若标题已被懒加载容器移除，
        // 则用首个已加载块所属的章节，而不是提前选中下方的标题。
        guard let next = nextValue() else { return }
        if value == nil || next.passed { value = next }
    }
}

enum HelpImageLayout {
    static let width: CGFloat = 520

    fileprivate static let samuraiEmblem = "images/cyberpunk2027/figures/2027-02.jpg"
    fileprivate static let towerPhoto = "images/cyberpunk2027/figures/2027-31.jpg"
    fileprivate static let cyberpsychosis = "images/cyberpunk2027/figures/2027-14.jpg"

    static func url(for name: String) -> URL? {
        let file = URL(fileURLWithPath: name).lastPathComponent
        return L10n.resource("Help/\(name)")
            ?? L10n.resource("Help/images/\(file)")
            ?? L10n.resource(name)
    }

    // 宫格每行最多三张，余图优先放在前几行，保留原来的 2+1、3+2 排法。
    static func gridRows(for count: Int) -> [Range<Int>] {
        guard count >= 3 else { return [0..<count] }
        let rowCount = max(2, (count + 2) / 3)
        let perRow = count / rowCount
        let extra = count % rowCount
        return (0..<rowCount).map { row in
            let start = row * perRow + min(row, extra)
            let length = perRow + (row < extra ? 1 : 0)
            return start..<(start + length)
        }
    }

    static func previewImages(_ urls: [URL?]) -> [HelpPreviewImage] {
        urls.enumerated().compactMap { index, url in
            guard let url, let image = NSImage(contentsOf: url),
                  image.size.width > 0, image.size.height > 0 else { return nil }
            return HelpPreviewImage(id: index, url: url, image: image)
        }
    }

    fileprivate static func size(for image: NSImage) -> CGSize {
        let original = image.size
        guard original.width > 0, original.height > 0 else {
            return CGSize(width: width, height: 300)
        }
        return CGSize(width: width, height: width * original.height / original.width)
    }
}

/// 以最宽的一张为准等高显示；窗口变窄时整组等比例缩小。
struct HelpIllustrationLayout: Layout {
    var maxWidth = HelpImageLayout.width
    var maxHeight: CGFloat = 480

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = min(proposal.width ?? maxWidth, maxWidth)
        let heights = subviews.map { $0.sizeThatFits(.init(width: width, height: nil)).height }
        return CGSize(width: width, height: min(maxHeight, heights.min() ?? 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let top = CGPoint(x: bounds.midX, y: bounds.minY)
        for image in subviews {
            image.place(at: top, anchor: .top, proposal: ProposedViewSize(bounds.size))
        }
    }
}

struct HelpMarkdownView: View {
    private static let textWidth: CGFloat = 740
    private static let horizontalPadding: CGFloat = 34
    static let maximumWidth = textWidth + 2 * horizontalPadding

    let blocks: [HelpBlock]
    var headingIDs: [Int: Int] = [:]
    let results: HelpSearchResults
    let activeMatch: HelpSearchMatch?
    var anchors = HelpHeadingAnchors()
    @State private var selection = HelpTextSelection()
    @State private var preview = HelpImagePreview.Presenter()

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 13) {
            ForEach(blocks) { block in
                HelpBlockView(block: block, results: results, activeMatch: activeMatch, anchor: anchors[block.id], preview: preview)
                    .environment(\.helpSelectionBlock, HelpSelectionBlock(selection: selection, id: block.id))
                    .background {
                        if let headingID = headingIDs[block.id] {
                            if headingID == block.id {
                                GeometryReader { geo in
                                    Color.clear.preference(
                                        key: HelpVisibleBlockKey.self,
                                        value: HelpVisibleBlockKey.heading(
                                            headingID, minY: geo.frame(in: .named(HelpScrollSpace.name)).minY
                                        )
                                    )
                                }
                            } else {
                                // 正文只提供固定的章节 ID，不跟踪段落、图片和播放器的位置。
                                Color.clear.preference(
                                    key: HelpVisibleBlockKey.self,
                                    value: .init(headingID: headingID)
                                )
                            }
                        }
                    }
                    .id(HelpScrollTarget.block(block.id))
            }
        }
        .frame(maxWidth: Self.textWidth, alignment: .leading)
        .padding(.horizontal, Self.horizontalPadding)
        .padding(.top, 22)
        .padding(.bottom, 40)
        .frame(maxWidth: .infinity)
        .background {
            PreviewHost(preview: preview).frame(width: 0, height: 0)
        }
        .task(priority: .background) {
            await Task.yield()
            if !Task.isCancelled { preview.prepare() }
        }
        .onDisappear { preview.dismiss() }
    }

    // 预览始终跟随所在手册，不依赖点击时哪个窗口恰好拥有焦点。
    private struct PreviewHost: NSViewRepresentable {
        let preview: HelpImagePreview.Presenter

        func makeNSView(context: Context) -> NSView { NSView() }
        func updateNSView(_ view: NSView, context: Context) { preview.host = view }
    }
}

struct HelpAdvisoryCard: View {
    let advisory: HelpReadingAdvisory
    let blockID: Int
    let font: NSFont
    let highlights: (HelpTextPart) -> HelpTextHighlights

    private let panel = HelpCutCornerPanel(cut: 16)
    private let yellow = NSColor(srgbRed: 253 / 255, green: 205 / 255, blue: 6 / 255, alpha: 1)
    private let red = NSColor(srgbRed: 1, green: 0.40, blue: 0.42, alpha: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            VStack(alignment: .leading, spacing: 14) {
                HelpRatingRow(slides: advisory.badges)
                text(advisory.summary, at: 1, font: font, color: NSColor(white: 0.94, alpha: 1), spacing: 5)
                photosensitivityWarning
                text(advisory.recommendation, at: 4,
                     font: .systemFont(ofSize: font.pointSize + 1, weight: .bold), color: yellow)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .background(Color(red: 0.06, green: 0.06, blue: 0.07))
        .clipShape(panel)
        .overlay {
            panel.stroke(Color(nsColor: yellow), lineWidth: 1.5).allowsHitTesting(false)
        }
        .environment(\.colorScheme, .dark)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(.black)
                .accessibilityHidden(true)
            text(advisory.title, at: 0, font: .systemFont(ofSize: font.pointSize + 4, weight: .heavy), color: .black)
                .fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: 0)
            HazardStripes()
                .fill(.black)
                .frame(maxWidth: 120)
                .frame(height: 18)
                .accessibilityHidden(true)
            if let age = advisory.badges.first?.alt {
                Text(verbatim: age)
                    .font(.system(size: 20, weight: .black, design: .monospaced))
                    .foregroundStyle(Color(nsColor: yellow))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(.black, in: HelpCutCornerPanel(cut: 6))
                    .fixedSize()
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(Color(nsColor: yellow))
    }

    private var photosensitivityWarning: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "bolt.trianglebadge.exclamationmark.fill")
                    .foregroundStyle(Color(nsColor: red))
                    .accessibilityHidden(true)
                text(advisory.warningTitle, at: 2, font: .systemFont(ofSize: font.pointSize, weight: .bold), color: red)
            }
            text(advisory.warning, at: 3, font: font, color: NSColor(white: 0.97, alpha: 1), spacing: 4)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.21, green: 0.065, blue: 0.09))
        .overlay(alignment: .leading) {
            Rectangle().fill(Color(nsColor: red)).frame(width: 3)
        }
    }

    private func text(_ source: String, at index: Int, font: NSFont, color: NSColor, spacing: CGFloat = 0) -> some View {
        let part = HelpTextPart.item(index)
        return HelpMarkdownText(
            source: source, font: font, color: color, lineSpacing: spacing,
            reportsIdealWidth: true, highlights: highlights(part)
        )
        .id(HelpScrollTarget.fragment(blockID, part))
    }

    private struct HazardStripes: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            let slant = rect.height * 0.6
            for x in stride(from: rect.maxX, through: rect.minX + slant + 7, by: -14) {
                path.addLines([
                    CGPoint(x: x, y: rect.minY), CGPoint(x: x - slant, y: rect.maxY),
                    CGPoint(x: x - slant - 7, y: rect.maxY), CGPoint(x: x - 7, y: rect.minY)
                ])
                path.closeSubpath()
            }
            return path
        }
    }
}

/// 保持标识等高，按整行、四列、两列依次换行，避免把最后一枚单独挤到下一行。
struct HelpRatingRow: View {
    let slides: [HelpSlide]

    var body: some View {
        let images = HelpImageLayout.previewImages(slides.map { HelpImageLayout.url(for: $0.name) })
        if !images.isEmpty {
            ViewThatFits(in: .horizontal) {
                badges(images, columns: images.count)
                badges(images, columns: 4)
                badges(images, columns: 2)
                badges(images, columns: 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func badges(_ images: [HelpPreviewImage], columns: Int) -> some View {
        let height: CGFloat = 68
        let starts = Array(stride(from: 0, to: images.count, by: columns))
        return Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(starts, id: \.self) { start in
                GridRow {
                    ForEach(images[start...].prefix(columns)) { item in
                        Image(nsImage: item.image)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: height * item.ratio, height: height)
                            .padding(.trailing, item.id == 0 && starts.count == 1 ? 6 : 0)
                            .accessibilityLabel(Text(verbatim: slides[item.id].alt))
                    }
                }
            }
        }
    }
}

/// 底图始终不透明，后续图片按顺序叠加，画幅由底图决定。
private struct HelpCrossfadeOverlay: View {
    let images: [NSImage]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.isDialogBackgroundLocked) private var locked
    @State private var visibleCount = 0
    private let fade = 1.5

    var body: some View {
        let autoplay = !reduceMotion && activeState != .inactive && !locked
        ZStack {
            ForEach(images.indices, id: \.self) { index in
                // 回到首图时，只淡出最上层，立即隐藏中间层，避免上一幕重现。
                let hideImmediately = visibleCount == 0 && index != images.count - 1
                Color.black
                    .overlay {
                        Image(nsImage: images[index])
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                    }
                    .compositingGroup()
                    .opacity(index < visibleCount ? 1 : 0)
                    .animation(hideImmediately ? nil : .easeInOut(duration: fade), value: visibleCount)
            }
        }
        .task(id: autoplay) {
            guard autoplay, !images.isEmpty else { return }
            do {
                while !Task.isCancelled {
                    try await Task.sleep(for: .seconds(3.5))
                    visibleCount = (visibleCount + 1) % (images.count + 1)
                    try await Task.sleep(for: .seconds(fade))
                }
            } catch { return }
        }
        .onDisappear { visibleCount = 0 }
    }
}

private struct HelpImageCarousel: View {
    let slides: [HelpSlide]
    let blockID: Int
    let results: HelpSearchResults
    let activeMatch: HelpSearchMatch?
    let preview: HelpImagePreview.Presenter
    var flashback = false
    @State private var selection = 0
    @State private var hoveringControls = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState

    var body: some View {
        let urls = slides.map { HelpImageLayout.url(for: $0.name) }
        VStack(spacing: 8) {
            if flashback {
                let animate = !reduceMotion && activeState != .inactive && activeMatch?.blockID != blockID
                let autoplay = animate && !hoveringControls && slides.count > 1
                HelpFlashbackSlides(urls: urls, selection: selection, animate: animate)
                    .task(id: autoplay ? selection : nil) {
                        guard autoplay else { return }
                        do {
                            try await Task.sleep(for: .seconds(4))
                            selection = (selection + 1) % slides.count
                        } catch { return }
                    }
                HStack(spacing: 12) { pageDots }
                    .onHover { hoveringControls = $0 }
            } else {
                let images = HelpImageLayout.previewImages(urls)
                let zoomLabel = L10n.t("help.zoomImage")
                HStack(spacing: 12) {
                    arrow(-1, symbol: "chevron.left", label: L10n.t("help.previousImage"))
                    pageDots
                    arrow(1, symbol: "chevron.right", label: L10n.t("help.nextImage"))
                    if let item = images.first(where: { $0.id == selection }) {
                        Button { preview.present(item, in: images) } label: {
                            Image(systemName: "plus.magnifyingglass").frame(width: 20, height: 20)
                        }
                        .accessibilityLabel(Text(verbatim: zoomLabel))
                        .accessibilityValue(Text(verbatim: slides[selection].alt))
                    }
                }

                HelpIllustrationLayout {
                    ForEach(images) { item in
                        Image(nsImage: item.image)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                            .onTapGesture { preview.present(item, in: images) }
                            .allowsHitTesting(item.id == selection)
                            .opacity(item.id == selection ? 1 : 0)
                            .accessibilityHidden(true)
                    }
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: selection)
            }

            if slides.indices.contains(selection) {
                let part = HelpTextPart.item(selection)
                HelpMarkdownText(
                    source: slides[selection].alt, font: .preferredFont(forTextStyle: .callout),
                    color: .secondaryLabelColor, alignment: .center,
                    highlights: results.highlights(blockID: blockID, part: part, current: activeMatch),
                    isLiteral: true
                )
                .id(HelpScrollTarget.fragment(blockID, part))
            }
        }
        .frame(maxWidth: flashback ? .infinity : HelpImageLayout.width)
        .frame(maxWidth: .infinity)
        .onChange(of: activeMatch, initial: true) { _, match in
            guard let match, match.blockID == blockID, case let .item(index) = match.part,
                  slides.indices.contains(index) else { return }
            selection = index
        }
    }

    private var pageDots: some View {
        ForEach(slides.indices, id: \.self) { index in
            Button { selection = index } label: {
                Circle()
                    .fill(index == selection ? Color.accentColor : Color.secondary.opacity(0.4))
                    .frame(width: 8, height: 8)
                    .frame(width: 20, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: slides[index].alt))
            .accessibilityAddTraits(index == selection ? .isSelected : [])
        }
    }

    private func arrow(_ step: Int, symbol: String, label: String) -> some View {
        Button {
            selection = (selection + step + slides.count) % slides.count
        } label: {
            Image(systemName: symbol).frame(width: 20, height: 20)
        }
        .accessibilityLabel(label)
    }
}

private struct HelpHeadingLink: ViewModifier {
    let anchor: String?
    @Environment(\.openURL) private var openURL
    @State private var hovering = false
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        if let anchor, let destination = URL(string: anchor) {
            HStack(alignment: .top, spacing: 4) {
                // 直接触发页内跳转，避免 Link 在悬停时显示锚点地址。
                Button { openURL(destination) } label: {
                    Image(systemName: "link")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 26, height: 22)
                        .opacity(hovering || focused ? 1 : 0)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focused($focused)
                .linkPointer()
                .accessibilityRemoveTraits(.isButton)
                .accessibilityAddTraits(.isLink)
                .accessibilityLabel(L10n.t("help.jumpToHeading"))
                .accessibilityValue(Text(verbatim: anchor))
                content
            }
            // 标题、间隙和图标共享悬停区域，移向图标时不会闪退。
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .padding(.leading, -30)
        } else {
            content
        }
    }
}

private struct HelpHoverReveal: ViewModifier {
    let isSearchTarget: Bool
    @State private var hovering = false

    func body(content: Content) -> some View {
        // 只改变文字透明度，保留段落高度和整行悬停区域。
        content
            .opacity(hovering || isSearchTarget ? 1 : 0)
            .animation(.easeInOut(duration: 0.18), value: hovering)
            .background(Color.clear)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .onDisappear { hovering = false }
    }
}

/// 每张图只注册一个 AppKit 光标区域，窗口重新获得焦点时由系统自动恢复。
private struct HelpGridCursor: NSViewRepresentable {
    func makeNSView(context: Context) -> CursorView { CursorView() }
    func updateNSView(_ nsView: CursorView, context: Context) {
        nsView.window?.invalidateCursorRects(for: nsView)
    }

    final class CursorView: NSView {
        override func resetCursorRects() {
            // SwiftUI 宿主未裁剪时，visibleRect 可能覆盖整个滚动视口。
            let rect = bounds.intersection(visibleRect)
            guard !rect.isEmpty else { return }
            addCursorRect(rect, cursor: .pointingHand)
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

private struct HelpGridThumbnail<Content: View>: View {
    let image: Content
    let alt: String
    let preview: () -> Void
    @Environment(\.isDialogBackgroundLocked) private var locked
    @State private var hovering = false

    var body: some View {
        let zoomLabel = Text(verbatim: L10n.t("help.zoomImage"))
        Button(action: preview) {
            image
                .allowsHitTesting(false) // GIF 的 NSImageView 也由外层按钮接收点击。
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "plus.magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(.black.opacity(0.6), in: Circle())
                        .padding(5)
                        .opacity(hovering ? 1 : 0)
                        .allowsHitTesting(false) // 悬停提示不能抢走按钮的鼠标命中区域。
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .overlay {
            if !locked {
                HelpGridCursor().allowsHitTesting(false)
            }
        }
        .accessibilityLabel(zoomLabel)
        .accessibilityValue(Text(verbatim: alt))
    }
}

/// 脚注只响应点击；搜索提示入口，不抢走查找框的焦点。
private struct HelpFigureFootnote: View {
    let title: String
    let groups: [String]
    let titleHighlights: HelpTextHighlights
    let highlights: [HelpTextHighlights]
    @State private var presented = false
    @State private var popoverEdge: Edge = .bottom

    private var activeGroup: Int? { highlights.firstIndex { $0.current != nil } }

    var body: some View {
        let current = titleHighlights.current != nil || activeGroup != nil
        let matched = !titleHighlights.ranges.isEmpty || highlights.contains { !$0.ranges.isEmpty }
        Button { presented.toggle() } label: {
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
        .onGeometryChange(for: Edge.self) { proxy in
            // 在阅读区内选择留白更多的一侧，避免靠近顶部时盖住工具栏。
            guard let viewport = proxy.bounds(of: .scrollView) else { return .bottom }
            return proxy.size.height / 2 <= viewport.midY ? .bottom : .top
        } action: { edge in
            popoverEdge = edge
        }
        .background {
            // 原生浮窗不受 ScrollView 裁剪。只在打开时跟踪按钮相对正文视口的位置。
            if presented {
                GeometryReader { proxy in
                    Color.clear.onChange(of: proxy.bounds(of: .scrollView)) { dismiss() }
                }
            }
        }
        .popover(isPresented: $presented, arrowEdge: popoverEdge) {
            HelpFootnoteContent(groups: groups, highlights: highlights, activeGroup: activeGroup)
        }
        .onDisappear(perform: dismiss)
    }

    private func dismiss() {
        guard presented else { return }
        withTransaction(\.disablesAnimations, true) { presented = false }
    }
}

struct HelpFootnoteContent: View {
    let groups: [String]
    let highlights: [HelpTextHighlights]
    let activeGroup: Int?

    var body: some View {
        FootnoteLayout {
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
        .padding(16)
        .environment(\.helpSelectionBlock, nil)
    }

    // 浮窗会尝试撑满可用高度。先按最长一行限宽，再用换行后的实际高度决定是否滚动。
    private struct FootnoteLayout: Layout {
        static let maxWidth: CGFloat = 336

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let content = subviews.first else { return .zero }
            let width = min(Self.maxWidth, ceil(content.sizeThatFits(.unspecified).width))
            let height = content.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
            return CGSize(width: width, height: min(228, ceil(height)))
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
                    lineSpacing: 4, alignment: .center, balancedWrapWidth: FootnoteLayout.maxWidth,
                    reportsIdealWidth: true, allowsSelection: false, underlinesLinks: false, highlights: highlights[i]
                )
                .id(i)
            }
        }
    }
}

private struct HelpBlockView: View {
    let block: HelpBlock
    let results: HelpSearchResults
    let activeMatch: HelpSearchMatch?
    let anchor: String?
    let preview: HelpImagePreview.Presenter

    private func highlights(_ part: HelpTextPart = .body) -> HelpTextHighlights {
        results.highlights(blockID: block.id, part: part, current: activeMatch)
    }

    private var bodyFont: NSFont {
        .systemFont(ofSize: max(14, NSFont.preferredFont(forTextStyle: .body).pointSize))
    }

    var body: some View {
        switch block.content {
        case let .heading(level, value):
            heading(value, level: level)
        case let .paragraph(value):
            let paragraph = inline(value, font: bodyFont, lineSpacing: 5)
                .frame(maxWidth: .infinity, alignment: .leading)
            if block.paragraphEffect == .glitchKeywords {
                HelpGlitchKeywords(source: value, fontSize: bodyFont.pointSize, highlights: highlights())
            } else if block.paragraphEffect == .shatter {
                HelpShatterTitle(source: value, fontSize: bodyFont.pointSize, highlights: highlights(),
                                 intro: block.shatterIntro)
            } else if block.revealOnHover {
                paragraph.modifier(HelpHoverReveal(isSearchTarget: activeMatch?.blockID == block.id))
            } else {
                paragraph
            }
        case let .list(items):
            VStack(alignment: .leading, spacing: 10) {
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Text(marker(for: item.marker))
                            .font(Font(bodyFont))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, alignment: .trailing)
                        inline(item.text, font: bodyFont, lineSpacing: 5, part: .item(item.id))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.leading, CGFloat(item.depth) * 18)
                    .id(HelpScrollTarget.fragment(block.id, .item(item.id)))
                }
            }
            .padding(.vertical, 2)
        case let .code(language, source):
            codeBlock(language: language, source: source)
        case let .monologue(monologue):
            VStack(spacing: 8) {
                HelpMonologueCard(
                    monologue: monologue, blockID: block.id, font: bodyFont,
                    originalHighlights: highlights(), attributionHighlights: highlights(.item(0))
                )
                figureCaption(at: 1)
            }
        case let .poem(text, attribution):
            poem(text, attribution: attribution)
        case let .advisory(advisory):
            HelpAdvisoryCard(advisory: advisory, blockID: block.id, font: bodyFont, highlights: highlights)
        case let .callout(.radio, value):
            VStack(alignment: .leading, spacing: 8) {
                HelpRadioCard(transcript: HelpMarkdownText(
                    source: value, font: bodyFont, color: NSColor(white: 0.94, alpha: 1),
                    lineSpacing: 5, alignment: .natural, highlights: highlights()
                ))
                if let credit = block.radioCredit {
                    radioCredit(credit)
                }
            }
        case let .callout(kind, value):
            callout(kind: kind, text: value)
        case let .chat(messages):
            HelpChatRows(messages: messages, blockID: block.id, searching: results.ranges[block.id] != nil) {
                message, beat, paused in
                chatRow(message, beat: beat, paused: paused)
            }
        case let .table(rows):
            table(rows)
        case let .image(name, alt):
            imageBlock(name: name, alt: alt)
        case let .carousel(slides):
            HelpImageCarousel(slides: slides, blockID: block.id, results: results, activeMatch: activeMatch, preview: preview)
        case let .flashbackCarousel(slides):
            VStack(spacing: 4) {
                HelpImageCarousel(slides: slides, blockID: block.id, results: results, activeMatch: activeMatch, preview: preview, flashback: true)
                figureCaption(at: slides.count)
            }
        case let .imageRow(slides):
            imageGroup(slides, grid: false)
        case let .imageGrid(slides):
            imageGroup(slides, grid: true)
        }
    }

    private func poem(_ text: String, attribution: String) -> some View {
        let size = bodyFont.pointSize
        let creditFont = NSFont.systemFont(ofSize: size - 1)
        let fontName: String = switch L10n.language {
        case .system, .zhCN: "Songti SC"
        case .zhTW: "Songti TC"
        case .ja: "HiraMinProN-W3"
        case .ko: "AppleMyungjo"
        default: "Georgia"
        }
        let font = NSFont(name: fontName, size: size) ?? .systemFont(ofSize: size)
        let stanzas = HelpBlock.poemStanzas(text)
        let isMultiStanza = stanzas.count > 1
        let rule = Rectangle().fill(Color.secondary.opacity(0.3)).frame(height: 1)
        return VStack(alignment: .center, spacing: 22) {
            HStack(spacing: 14) {
                rule
                if isMultiStanza {
                    // 三枚交叠的菱形，像织物上的经纬纹。
                    HStack(spacing: -2) {
                        ForEach(0..<3) { _ in
                            Rectangle().stroke(Color.secondary, lineWidth: 1)
                                .frame(width: 10, height: 10)
                                .rotationEffect(.degrees(45))
                        }
                    }
                } else {
                    // 一枚带斜槽的铁月亮，呼应开篇的月亮与螺丝。
                    Circle()
                        .fill(LinearGradient(colors: [.gray.opacity(0.35), .gray],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 18, height: 18)
                        .overlay {
                            Capsule().fill(Color.primary.opacity(0.45))
                                .frame(width: 13, height: 1.5)
                                .rotationEffect(.degrees(-35))
                        }
                }
                rule
            }
            .frame(maxWidth: 168)
            .accessibilityHidden(true)

            ForEach(stanzas, id: \.part) { stanza in
                HelpMarkdownText(
                    source: stanza.text, font: font, lineSpacing: 7,
                    alignment: .center, highlights: highlights(stanza.part), isLiteral: true
                )
                .id(HelpScrollTarget.fragment(block.id, stanza.part))
            }
            HelpMarkdownText(
                source: attribution, font: creditFont, color: .secondaryLabelColor,
                lineSpacing: 4, alignment: .center, highlights: highlights(.item(0)), isLiteral: true
            )
            .id(HelpScrollTarget.fragment(block.id, .item(0)))
            if let note = block.poemNote {
                VStack(spacing: 9) {
                    rule.frame(maxWidth: HelpImageLayout.width)
                    HelpMarkdownText(
                        source: note, font: .preferredFont(forTextStyle: .callout),
                        color: .secondaryLabelColor, lineSpacing: 3, alignment: .center,
                        highlights: highlights(.item(1))
                    )
                    .id(HelpScrollTarget.fragment(block.id, .item(1)))
                }
            }
        }
        .padding(.vertical, 26)
        .frame(maxWidth: .infinity)
    }

    private func radioCredit(_ text: String) -> some View {
        let part = HelpTextPart.item(0)
        let font = NSFont.preferredFont(forTextStyle: .callout)
        return HStack(alignment: .top, spacing: 6) {
            Image(systemName: HelpCalloutKind.radio.symbol)
                .font(Font(font))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            inline(text, font: font, color: .secondaryLabelColor, lineSpacing: 3, part: part)
        }
        .padding(.horizontal, 4)
        .id(HelpScrollTarget.fragment(block.id, part))
    }

    private func chatRow(_ message: HelpChatMessage, beat: Int, paused: Bool) -> some View {
        let isSystem = message.role == .system
        let isRight = message.role == .right
        let text = HelpMarkdownText(
            source: message.text,
            font: isSystem ? .preferredFont(forTextStyle: .callout) : bodyFont,
            color: isSystem ? .secondaryLabelColor : .labelColor,
            lineSpacing: 2,
            alignment: isSystem ? .center : .natural,
            reportsIdealWidth: true,
            highlights: highlights(.item(message.id))
        )
        // 短消息按正文宽度收拢，长译文和窄窗口下允许换行。
        let content = ViewThatFits(in: .horizontal) {
            text.fixedSize()
            text
        }
        return Group {
            if message.role == .glitch || message.isGlitchBubble {
                HelpGlitchMessage(
                    message: message, fontSize: bodyFont.pointSize, highlights: text.highlights,
                    beat: beat, paused: paused
                )
            } else if isSystem {
                HStack(spacing: 5) {
                    Image(systemName: "bell.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    content
                }
                .frame(maxWidth: .infinity, alignment: .center)
            } else {
                content
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(
                        isRight ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                    )
                    .frame(maxWidth: .infinity, alignment: isRight ? .trailing : .leading)
                    .padding(isRight ? .leading : .trailing, 40)
            }
        }
    }

    private func heading(_ value: String, level: Int) -> some View {
        let style: (sizeIncrease: CGFloat, spacing: CGFloat) = switch level {
        case 1: (12, 0)
        case 2: (7, 22)
        case 3: (4, 10)
        default: (2, 5)
        }
        let font = NSFont.systemFont(
            ofSize: bodyFont.pointSize + style.sizeIncrease,
            weight: level == 1 ? .bold : .semibold
        )
        return Group {
            if level == 2, let title = HelpCyberpunkHeading(source: value, highlights: highlights()) {
                title
            } else if let effect = block.headingEffect {
                HelpGlitchHeading(source: value, font: font, effect: effect, highlights: highlights())
            } else {
                inline(value, font: font, color: .labelColor)
            }
        }
        .accessibilityAddTraits(.isHeader)
        .modifier(HelpHeadingLink(anchor: anchor))
        .padding(.top, style.spacing)
    }

    private func codeBlock(language: String, source: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                if !language.isEmpty {
                    Text(language.uppercased())
                        .font(.caption.weight(.semibold))
                        .tracking(0.5)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                CopyCommandButton(command: source)
            }
            ScrollView(.horizontal) {
                HighlightedCodeText(source: source, language: language, highlights: highlights())
                    .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.primary.opacity(0.08)))
    }

    private func callout(kind: HelpCalloutKind, text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: kind.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(kind.tint)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 5) {
                Text(kind == .important ? L10n.t("help.important") : kind.rawValue)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.primary)
                inline(text, font: bodyFont, lineSpacing: 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(kind.tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(kind.tint)
                .frame(width: 3)
                .padding(.vertical, 9)
        }
    }

    @ViewBuilder
    private func table(_ rows: [[String]]) -> some View {
        if let columns = rows.map(\.count).max(), columns > 0 {
            let layout = HelpTableLayout(columnCount: columns)
            let grid = layout {
                ForEach(rows.indices, id: \.self) { row in
                    ForEach(0..<columns, id: \.self) { column in
                        let value = column < rows[row].count ? rows[row][column] : ""
                        HelpMarkdownText(
                            source: value,
                            font: row == 0 ? Self.semibold(.subheadline) : .preferredFont(forTextStyle: .body),
                            lineSpacing: 2,
                            reportsIdealWidth: true,
                            highlights: highlights(.cell(row, column))
                        )
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(row == 0 ? Color.primary.opacity(0.045) : .clear)
                        .overlay(alignment: .leading) {
                            if column > 0 { Rectangle().fill(.quaternary).frame(width: 1) }
                        }
                        .overlay(alignment: .top) {
                            if row > 0 { Rectangle().fill(.quaternary).frame(height: 1) }
                        }
                        .id(HelpScrollTarget.fragment(block.id, .cell(row, column)))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.quaternary))

            // 直接采用正文给出的宽度，只有各列连最小宽度都放不下时才滚动。
            ViewThatFits(in: .horizontal) {
                grid.frame(idealWidth: layout.minimumWidth)
                ScrollView(.horizontal) {
                    grid.frame(width: layout.minimumWidth)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            }
        }
    }

    private func imageGroup(_ slides: [HelpSlide], grid: Bool) -> some View {
        let images = HelpImageLayout.previewImages(slides.map { HelpImageLayout.url(for: $0.name) })
        let rows = grid
            ? HelpImageLayout.gridRows(for: images.count).map { images[$0] }
            : [images[...]]
        return VStack(spacing: 4) {
            if !images.isEmpty {
                // 以首行高度为单位，统一横纵间距。每行扣除间距后按原图宽高比铺满同一宽度。
                let gap: CGFloat = 0.03
                let ratios = rows.map { row in row.reduce(CGFloat.zero) { $0 + $1.ratio } }
                let width = ratios[0] + gap * CGFloat(rows[0].count - 1)
                let heights = rows.indices.map { (width - gap * CGFloat(rows[$0].count - 1)) / ratios[$0] }
                let height = heights.reduce(0, +) + gap * CGFloat(rows.count - 1)
                GeometryReader { geometry in
                    let scale = geometry.size.width / width
                    VStack(spacing: gap * scale) {
                        ForEach(rows.indices, id: \.self) { index in
                            let rowHeight = heights[index] * scale
                            HStack(alignment: .top, spacing: gap * scale) {
                                ForEach(rows[index]) { item in
                                    let size = CGSize(width: rowHeight * item.ratio, height: rowHeight)
                                    let thumbnail = imageContent(url: item.url, image: item.image, size: size)
                                    let alt = accessibilityAlt(slides[item.id].alt)
                                    if grid {
                                        HelpGridThumbnail(image: thumbnail, alt: alt) {
                                            preview.present(item, in: images)
                                        }
                                    } else {
                                        thumbnail
                                            .accessibilityElement(children: .ignore)
                                            .accessibilityLabel(alt)
                                    }
                                }
                            }
                        }
                    }
                }
                .aspectRatio(width / height, contentMode: .fit)
                .frame(maxWidth: HelpImageLayout.width)
            }
            ForEach(slides.indices, id: \.self) { index in
                let part = HelpTextPart.item(index)
                let alt = slides[index].alt
                if !highlights(part).ranges.isEmpty || (showsCaption(alt) && !images.contains { $0.id == index }) {
                    imageCaption(alt, part: part)
                        .id(HelpScrollTarget.fragment(block.id, part))
                }
            }
            figureCaption(at: slides.count)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private func imageContent(url: URL, image: NSImage, size: CGSize) -> some View {
        Group {
            if url.pathExtension.lowercased() == "gif" {
                HelpAnimatedImage(url: url, size: size)
            } else {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func imageBlock(name: String, alt: String) -> some View {
        VStack(spacing: 8) {
            if let url = HelpImageLayout.url(for: name), let nsImage = NSImage(contentsOf: url) {
                Group {
                    if url.lastPathComponent.hasPrefix("yp-") || name == HelpImageLayout.towerPhoto {
                        HelpIllustrationLayout {
                            Image(nsImage: nsImage)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                        }
                    } else {
                        let size = HelpImageLayout.size(for: nsImage)
                        GeometryReader { geometry in
                            if name == HelpImageLayout.cyberpsychosis {
                                let highlighted = !highlights().ranges.isEmpty || !highlights(.item(0)).ranges.isEmpty
                                HelpGlitchImage(image: nsImage, highlighted: highlighted)
                            } else {
                                imageContent(url: url, image: nsImage, size: geometry.size)
                                    .overlay {
                                        if !block.crossfadeImages.isEmpty {
                                            let frames = block.crossfadeImages.compactMap { name in
                                                HelpImageLayout.url(for: name).flatMap { NSImage(contentsOf: $0) }
                                            }
                                            HelpCrossfadeOverlay(images: frames)
                                        }
                                    }
                            }
                        }
                        .aspectRatio(size.width / size.height, contentMode: .fit)
                        .frame(maxWidth: name == HelpImageLayout.samuraiEmblem ? 260 : HelpImageLayout.width)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityAlt(alt))
                if !highlights().ranges.isEmpty {
                    imageCaption(alt)
                }
            } else if showsCaption(alt) || !highlights().ranges.isEmpty {
                imageCaption(alt)
            }
            figureCaption(at: 0)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func figureCaption(at index: Int) -> some View {
        if let caption = block.imageCaption {
            if block.footnoteGroups.isEmpty {
                let part = HelpTextPart.item(index)
                imageCaption(caption, part: part, isLiteral: false)
                    .id(HelpScrollTarget.fragment(block.id, part))
            } else {
                HelpFigureFootnote(
                    title: caption, groups: block.footnoteGroups,
                    titleHighlights: highlights(.footnoteTitle),
                    highlights: block.footnoteGroups.indices.map { highlights(.footnote($0)) }
                )
                .id(HelpScrollTarget.fragment(block.id, .footnoteTitle))
            }
        }
    }

    private func imageCaption(_ text: String, part: HelpTextPart = .body, isLiteral: Bool = true) -> some View {
        HelpMarkdownText(
            source: text, font: .preferredFont(forTextStyle: .callout), color: .secondaryLabelColor,
            alignment: .center, highlights: highlights(part), isLiteral: isLiteral
        )
        .frame(maxWidth: HelpImageLayout.width)
    }

    private func showsCaption(_ alt: String) -> Bool {
        let trimmed = alt.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed.compare("Image", options: .caseInsensitive) != .orderedSame
    }

    private func accessibilityAlt(_ alt: String) -> String {
        showsCaption(alt) ? alt : ""
    }

    private func inline(
        _ source: String,
        font: NSFont,
        color: NSColor = .labelColor,
        lineSpacing: CGFloat = 0,
        part: HelpTextPart = .body
    ) -> some View {
        HelpMarkdownText(
            source: source,
            font: font,
            color: color,
            lineSpacing: lineSpacing,
            highlights: highlights(part)
        )
    }

    private static func semibold(_ style: NSFont.TextStyle) -> NSFont {
        let size = NSFont.preferredFont(forTextStyle: style).pointSize
        return .systemFont(ofSize: size, weight: .semibold)
    }

    private func marker(for marker: HelpListItem.Marker) -> String {
        switch marker {
        case .bullet:
            "•"
        case let .numbered(number):
            "\(number)."
        }
    }
}

private struct HelpAnimatedImage: NSViewRepresentable {
    let url: URL
    let size: CGSize

    func makeNSView(context: Context) -> NSImageView {
        let view = HelpGIFImageView()
        view.imageScaling = .scaleAxesIndependently
        view.animates = true
        view.canDrawSubviewsIntoLayer = true
        view.imageFrameStyle = .none
        view.imageAlignment = .alignCenter
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        view.image = NSImage(contentsOf: url)
        return view
    }

    func updateNSView(_ nsView: NSImageView, context: Context) {
        if nsView.image == nil {
            nsView.image = NSImage(contentsOf: url)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSImageView, context: Context) -> CGSize? {
        size
    }
}

private final class HelpGIFImageView: NSImageView {
    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }
}
