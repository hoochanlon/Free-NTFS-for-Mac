import SwiftUI
import AppKit
import QuickLook

enum HelpScrollTarget: Hashable {
    case block(Int)
    case fragment(Int, HelpTextPart)
}

enum HelpScrollSpace {
    static let name = "help-scroll"
}

/// Lazy 容器只上报窗口内的块；章节由阅读线（刚越过视口顶部的块）反推，不能取 minY 最小的旧块。
enum HelpVisibleBlockKey: PreferenceKey {
    static let defaultValue: [Int: CGFloat] = [:]

    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

private enum HelpImageLayout {
    static let width: CGFloat = 520

    static func url(for name: String) -> URL? {
        let file = URL(fileURLWithPath: name).lastPathComponent
        return L10n.resource("Help/images/\(file)")
            ?? L10n.resource("Help/\(name)")
            ?? L10n.resource(name)
    }

    static func size(for image: NSImage) -> CGSize {
        let original = image.size
        guard original.width > 0, original.height > 0 else {
            return CGSize(width: width, height: 300)
        }
        return CGSize(width: width, height: width * original.height / original.width)
    }
}

/// 科普图以最宽的一张为准等高显示；窗口变窄时整组等比例缩小。
private struct HelpIllustrationLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = min(proposal.width ?? HelpImageLayout.width, HelpImageLayout.width)
        let heights = subviews.map { $0.sizeThatFits(.init(width: width, height: nil)).height }
        return CGSize(width: width, height: min(480, heights.min() ?? 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let top = CGPoint(x: bounds.midX, y: bounds.minY)
        for image in subviews {
            image.place(at: top, anchor: .top, proposal: ProposedViewSize(bounds.size))
        }
    }
}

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

struct HelpMarkdownView: View {
    let blocks: [HelpBlock]
    let results: HelpSearchResults
    let activeMatch: HelpSearchMatch?
    var anchors = HelpHeadingAnchors()

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 13) {
            ForEach(blocks) { block in
                HelpBlockView(block: block, results: results, activeMatch: activeMatch, anchor: anchors[block.id])
                    .background {
                        GeometryReader { geo in
                            Color.clear.preference(
                                key: HelpVisibleBlockKey.self,
                                value: [block.id: geo.frame(in: .named(HelpScrollSpace.name)).minY]
                            )
                        }
                    }
                    .id(HelpScrollTarget.block(block.id))
            }
        }
        .frame(maxWidth: 740, alignment: .leading)
        .padding(.horizontal, 34)
        .padding(.top, 22)
        .padding(.bottom, 40)
        .frame(maxWidth: .infinity)
    }
}

private struct HelpImageCarousel: View {
    let slides: [HelpSlide]
    let blockID: Int
    let results: HelpSearchResults
    let activeMatch: HelpSearchMatch?
    @State private var selection = 0
    @State private var previewURL: URL?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let urls = slides.map { HelpImageLayout.url(for: $0.name) }
        let zoomLabel = L10n.t("help.zoomImage")
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                arrow(-1, symbol: "chevron.left", label: L10n.t("help.previousImage"))
                ForEach(slides.indices, id: \.self) { index in
                    Button { selection = index } label: {
                        Circle()
                            .fill(index == selection ? Color.accentColor : Color.secondary.opacity(0.4))
                            .frame(width: 8, height: 8)
                            .frame(width: 20, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(slides[index].alt)
                    .accessibilityLabel(Text(verbatim: slides[index].alt))
                    .accessibilityAddTraits(index == selection ? .isSelected : [])
                }
                arrow(1, symbol: "chevron.right", label: L10n.t("help.nextImage"))
                if urls.indices.contains(selection), let url = urls[selection] {
                    Button { previewURL = url } label: {
                        Image(systemName: "plus.magnifyingglass").frame(width: 20, height: 20)
                    }
                    .help(zoomLabel)
                    .accessibilityLabel(Text(verbatim: zoomLabel))
                    .accessibilityValue(Text(verbatim: slides[selection].alt))
                }
            }

            HelpIllustrationLayout {
                ForEach(slides.indices, id: \.self) { index in
                    if let url = urls[index], let image = NSImage(contentsOf: url) {
                        Image(nsImage: image)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                            .onTapGesture { previewURL = url }
                            .help(zoomLabel)
                            .allowsHitTesting(index == selection)
                            .opacity(index == selection ? 1 : 0)
                            .accessibilityHidden(true)
                    }
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: selection)
            .quickLookPreview($previewURL, in: urls.compactMap { $0 })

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
        .frame(maxWidth: HelpImageLayout.width)
        .frame(maxWidth: .infinity)
        .onChange(of: activeMatch, initial: true) { _, match in
            guard let match, match.blockID == blockID, case let .item(index) = match.part,
                  slides.indices.contains(index) else { return }
            selection = index
        }
    }

    private func arrow(_ step: Int, symbol: String, label: String) -> some View {
        Button {
            selection = (selection + step + slides.count) % slides.count
        } label: {
            Image(systemName: symbol).frame(width: 20, height: 20)
        }
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct HelpHeadingLink: ViewModifier {
    let anchor: String?
    @State private var hovering = false
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        if let anchor, let destination = URL(string: anchor) {
            let hint = L10n.t("help.jumpToHeading")
            HStack(alignment: .top, spacing: 4) {
                Link(destination: destination) {
                    Image(systemName: "link")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 26, height: 22)
                        .opacity(hovering || focused ? 1 : 0)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focused($focused)
                .help(hint)
                .accessibilityLabel(hint)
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

private struct HelpBlockView: View {
    let block: HelpBlock
    let results: HelpSearchResults
    let activeMatch: HelpSearchMatch?
    let anchor: String?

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
            inline(value, font: bodyFont, lineSpacing: 5)
                .frame(maxWidth: .infinity, alignment: .leading)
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
        case let .callout(.radio, value):
            HelpRadioCard(transcript: HelpMarkdownText(
                source: value, font: bodyFont, color: NSColor(white: 0.94, alpha: 1),
                lineSpacing: 5, alignment: .natural, highlights: highlights()
            ))
        case let .callout(kind, value):
            callout(kind: kind, text: value)
        case let .chat(messages):
            VStack(spacing: 8) {
                ForEach(messages) { message in
                    chatRow(message)
                        .id(HelpScrollTarget.fragment(block.id, .item(message.id)))
                }
            }
        case let .table(rows):
            table(rows)
        case let .image(name, alt):
            imageBlock(name: name, alt: alt)
        case let .carousel(slides):
            HelpImageCarousel(slides: slides, blockID: block.id, results: results, activeMatch: activeMatch)
        case let .imageRow(slides):
            imageRow(slides)
        }
    }

    private func chatRow(_ message: HelpChatMessage) -> some View {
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
                HelpGlitchMessage(message: message, fontSize: bodyFont.pointSize, highlights: text.highlights)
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
        return inline(value, font: font, color: .labelColor)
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

    private struct RowImage: Identifiable {
        let id: Int
        let url: URL
        let image: NSImage
        var ratio: CGFloat { image.size.width / image.size.height }
    }

    private func imageRow(_ slides: [HelpSlide]) -> some View {
        let images = slides.indices.compactMap { index -> RowImage? in
            guard let url = HelpImageLayout.url(for: slides[index].name),
                  let image = NSImage(contentsOf: url), image.size.width > 0, image.size.height > 0 else { return nil }
            return RowImage(id: index, url: url, image: image)
        }
        // 将间距也计入整行宽高比，让动图和静态图随正文宽度等高缩放。
        let gapRatio: CGFloat = 0.03
        let ratio = images.reduce(CGFloat.zero) { $0 + $1.ratio } + gapRatio * CGFloat(max(0, images.count - 1))
        return VStack(spacing: 4) {
            if !images.isEmpty {
                GeometryReader { geometry in
                    let height = geometry.size.height
                    HStack(alignment: .top, spacing: height * gapRatio) {
                        ForEach(images) { item in
                            imageContent(url: item.url, image: item.image,
                                         size: CGSize(width: height * item.ratio, height: height))
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(accessibilityAlt(slides[item.id].alt))
                        }
                    }
                }
                .aspectRatio(ratio, contentMode: .fit)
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
                    if url.lastPathComponent.hasPrefix("yp-") || url.lastPathComponent == "sh-1.jpg" {
                        HelpIllustrationLayout {
                            Image(nsImage: nsImage)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                        }
                    } else {
                        let size = HelpImageLayout.size(for: nsImage)
                        GeometryReader { geometry in
                            if url.lastPathComponent == "cyberninja.jpg" {
                                let highlighted = !highlights().ranges.isEmpty || !highlights(.item(0)).ranges.isEmpty
                                HelpGlitchImage(image: nsImage, highlighted: highlighted)
                            } else {
                                imageContent(url: url, image: nsImage, size: geometry.size)
                            }
                        }
                        .aspectRatio(size.width / size.height, contentMode: .fit)
                        .frame(maxWidth: HelpImageLayout.width)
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
            if let caption = block.imageCaption {
                let part = HelpTextPart.item(0)
                imageCaption(caption, part: part, isLiteral: false)
                    .id(HelpScrollTarget.fragment(block.id, part))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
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

/// 测量时使用独立的文本容器，避免 SwiftUI 试探列宽时改变屏幕上的换行位置。
final class HelpTableTextMeasurement {
    private let storage: NSTextStorage
    private let layout = NSLayoutManager()
    private let container = NSTextContainer(size: NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
    let idealWidth: CGFloat

    init(_ text: NSAttributedString) {
        storage = NSTextStorage(attributedString: text)
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        layout.ensureLayout(for: container)
        idealWidth = ceil(layout.usedRect(for: container).width)
    }

    func size(for width: CGFloat?, minimumHeight: CGFloat) -> CGSize {
        let width = width.flatMap { $0.isFinite ? $0 : nil } ?? idealWidth
        container.containerSize = NSSize(width: max(1, width), height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
        return CGSize(width: max(0, width), height: max(minimumHeight, ceil(layout.usedRect(for: container).maxY)))
    }
}

/// 气泡、插图和广播依次撕裂，静止期间不逐帧刷新。
private struct HelpGlitchPulse<Content: View>: View {
    let delayMilliseconds: Int
    let highlighted: Bool
    @ViewBuilder let content: (CGFloat) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState
    @State private var hovering = false
    @State private var shift: CGFloat = 0

    var body: some View {
        let animate = !reduceMotion && activeState != .inactive && !hovering && !highlighted
        content(animate ? shift : 0)
            .onHover { hovering = $0 }
            .task(id: animate) {
                shift = 0
                guard animate else { return }
                do {
                    try await Task.sleep(for: .milliseconds(delayMilliseconds))
                    while !Task.isCancelled {
                        for step: CGFloat in [3, -6, 8, -6, 8, 2, -1, 0] {
                            shift = step
                            try await Task.sleep(for: .milliseconds(65))
                        }
                        try await Task.sleep(for: .seconds(5))
                    }
                } catch { return }
            }
    }
}

private struct HelpGlitchImage: View {
    let image: NSImage
    let highlighted: Bool

    var body: some View {
        let source = Image(nsImage: image).resizable().interpolation(.high)
        let cyan = Color(nsColor: HelpGlitchBroadcast.cyan)
        let pink = Color(nsColor: HelpGlitchBroadcast.pink)
        HelpGlitchPulse(delayMilliseconds: 530, highlighted: highlighted) { shift in
            source.overlay {
                if shift != 0 {
                    Canvas { context, size in
                        let original = context.resolve(source)
                        let bounds = CGRect(origin: .zero, size: size)
                        let displacement = shift * size.width / HelpImageLayout.width

                        // 只重绘撕裂带；底图留在原位，横移时边缘也不会露白。
                        func tear(_ top: CGFloat, _ height: CGFloat, _ strength: CGFloat) {
                            let dx = displacement * strength
                            let y = (top + shift * 0.003) * size.height
                            let rect = CGRect(x: 0, y: y, width: size.width, height: max(1, height * size.height))
                            var strip = context
                            strip.clip(to: Path(rect))
                            strip.draw(original, in: bounds.offsetBy(dx: dx, dy: 0))
                            strip.blendMode = .screen
                            strip.opacity = Double(abs(shift)) * 0.05
                            strip.addFilter(.colorMultiply(dx > 0 ? cyan : pink))
                            strip.draw(original, in: bounds.offsetBy(dx: -dx * 0.5, dy: 0))
                        }

                        tear(0.18, 0.012, -1.1)
                        tear(0.34, 0.065, 1.8)
                        tear(0.41, 0.016, -2.4)
                        tear(0.56, 0.042, -1.5)
                        tear(0.73, 0.009, 2.1)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
        }
    }
}

private struct HelpGlitchMessage: View {
    let message: HelpChatMessage
    let fontSize: CGFloat
    let highlights: HelpTextHighlights

    var body: some View {
        let isRight = message.role == .glitchRight
        let delay = message.isGlitchBubble ? (isRight ? 410 : 160) : 650
        HelpGlitchPulse(delayMilliseconds: delay, highlighted: !highlights.ranges.isEmpty) { shift in
            if message.isGlitchBubble {
                bubble(isRight: isRight, offset: isRight ? -shift : shift)
            } else {
                HelpGlitchBroadcast(
                    source: message.text, font: .systemFont(ofSize: fontSize, weight: .semibold),
                    highlights: highlights, offset: shift
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: isRight ? .trailing : .leading)
    }

    private func bubble(isRight: Bool, offset: CGFloat) -> some View {
        let text = HelpMarkdownText(
            source: message.text, font: .monospacedSystemFont(ofSize: fontSize + 3, weight: .bold),
            color: NSColor(white: 0.98, alpha: 1), reportsIdealWidth: true,
            highlights: highlights, isLiteral: true, glitchShift: offset
        )
        return ViewThatFits(in: .horizontal) {
            text.fixedSize()
            text
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 13)
        .background {
            Canvas { context, size in
                let cyan = Color(nsColor: HelpGlitchBroadcast.cyan)
                let pink = Color(nsColor: HelpGlitchBroadcast.pink)
                let edge = isRight ? pink : cyan
                let echo = isRight ? cyan : pink
                let w = size.width - 4, h = size.height - 4
                var outline = Path()
                outline.addLines([
                    CGPoint(x: 11, y: 2), CGPoint(x: w - 10, y: 2), CGPoint(x: w, y: 12),
                    CGPoint(x: w, y: h), CGPoint(x: 3, y: h), CGPoint(x: 11, y: h - 9)
                ])
                outline.closeSubpath()
                context.stroke(outline.offsetBy(dx: 2 + offset / 3, dy: 2), with: .color(echo), lineWidth: 1.5)
                context.fill(outline, with: .color(Color(nsColor: HelpGlitchBroadcast.panel)))
                context.stroke(outline, with: .color(edge), lineWidth: 1.5)
                context.clip(to: outline)
                for y in stride(from: CGFloat(5), to: h, by: 4) {
                    context.fill(Path(CGRect(x: 0, y: y, width: w, height: 1)), with: .color(edge.opacity(0.10)))
                }
                for i in 0..<3 {
                    let x = 16 + CGFloat(i) * 6 + offset / 2
                    context.fill(Path(CGRect(x: x, y: 2, width: 3, height: 5)), with: .color(HelpCalloutKind.radio.tint))
                }
                context.fill(Path(CGRect(x: w - 32 + offset, y: h - 4, width: 24, height: 3)), with: .color(edge))
            }
            .scaleEffect(x: isRight ? -1 : 1, y: 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

private struct HelpGlitchBroadcast: View {
    let source: String
    let font: NSFont
    let highlights: HelpTextHighlights
    let offset: CGFloat

    static let panel = NSColor(srgbRed: 0.045, green: 0.05, blue: 0.105, alpha: 1)
    static let cyan = NSColor(srgbRed: 0.16, green: 0.94, blue: 1, alpha: 1)
    static let pink = NSColor(srgbRed: 1, green: 0.18, blue: 0.52, alpha: 1)

    var body: some View {
        HelpMarkdownText(
            source: source, font: font, color: NSColor(white: 0.96, alpha: 1),
            lineSpacing: 3, alignment: .center, highlights: highlights, glitchShift: offset
        )
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .background(Color(nsColor: Self.panel))
        .overlay {
            Canvas { context, size in
                let cyan = Color(nsColor: Self.cyan)
                let pink = Color(nsColor: Self.pink)
                let yellow = HelpCalloutKind.radio.tint
                func bar(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: Color) {
                    context.fill(Path(CGRect(x: x, y: y, width: width, height: height)), with: .color(color))
                }
                bar(0, 0, 3, size.height, cyan)
                bar(3, 0, 32, 2, yellow)
                bar(size.width - 3, 0, 3, size.height, pink)
                bar(size.width - 35, size.height - 2, 32, 2, yellow)
                guard offset != 0 else { return }
                // 彩条与字形使用同一拍，倒带时一起跳回上一帧。
                let x = size.width * (0.5 + offset / 24)
                bar(x - 32, 4, 56, 2, cyan)
                bar(x + 28, 4, 9, 2, pink)
                bar(size.width - x, size.height - 7, 44, 3, pink)
                bar(size.width - x - 18, size.height - 6, 14, 1, yellow)
                bar(0, size.height * 0.35 + offset, 12, 3, pink)
                bar(size.width - 14, size.height * 0.65 - offset, 14, 2, cyan)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .clipped()
    }
}

/// AppKit 文本：SwiftUI `Text` 的 markdown 链接在 macOS 上不会出手形。
struct HelpMarkdownText: NSViewRepresentable {
    let source: String
    let font: NSFont
    var color: NSColor = .labelColor
    var lineSpacing: CGFloat = 0
    var alignment: NSTextAlignment = .left
    var reportsIdealWidth = false
    var displaysLinkToolTips = true
    var highlights = HelpTextHighlights()
    var isLiteral = false
    var glitchShift: CGFloat = 0

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        var highlights = HelpTextHighlights()
        var isLiteral = false
        var source = ""
        var fontSize: CGFloat = 0
        var lineSpacing: CGFloat = -1
        var alignment: NSTextAlignment = .natural
        var tableMeasurement: HelpTableTextMeasurement?
    }

    func makeNSView(context: Context) -> HelpLinkTextView {
        let view = HelpLinkTextView()
        view.drawsBackground = false
        view.backgroundColor = .clear
        view.isEditable = false
        view.isSelectable = true
        view.isRichText = true
        view.isVerticallyResizable = false
        view.isHorizontallyResizable = false
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.textContainer?.widthTracksTextView = true
        view.textContainer?.heightTracksTextView = false
        view.isAutomaticLinkDetectionEnabled = false
        view.focusRingType = .none
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.linkTextAttributes = [
            .foregroundColor: NSColor.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .cursor: NSCursor.pointingHand
        ]
        return view
    }

    func updateNSView(_ view: HelpLinkTextView, context: Context) {
        view.displaysLinkToolTips = displaysLinkToolTips
        view.openAnchor = context.environment.openURL
        if view.glitchShift != glitchShift {
            view.glitchShift = glitchShift
            view.needsDisplay = true
        }
        let changed = context.coordinator.source != source
            || context.coordinator.isLiteral != isLiteral
            || context.coordinator.fontSize != font.pointSize
            || context.coordinator.lineSpacing != lineSpacing
            || context.coordinator.alignment != alignment
            || (context.coordinator.tableMeasurement != nil) != reportsIdealWidth
        if changed {
            let parsed = isLiteral ? NSAttributedString(string: source) : HelpInlineText.parse(source)
            let text = Self.attributed(parsed, font: font, color: color, lineSpacing: lineSpacing, alignment: alignment)
            view.textStorage?.setAttributedString(text)
            context.coordinator.isLiteral = isLiteral
            context.coordinator.tableMeasurement = reportsIdealWidth ? HelpTableTextMeasurement(text) : nil
            context.coordinator.source = source
            context.coordinator.fontSize = font.pointSize
            context.coordinator.lineSpacing = lineSpacing
            context.coordinator.alignment = alignment
            view.window?.invalidateCursorRects(for: view)
            view.invalidateIntrinsicContentSize()
        }
        guard changed || highlights != context.coordinator.highlights else { return }
        context.coordinator.highlights = highlights
        guard let layout = view.layoutManager, let storage = view.textStorage else { return }
        // 临时属性不影响原有链接、选择、复制内容或表格测量。
        layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange: NSRange(location: 0, length: storage.length))
        for range in highlights.ranges where NSMaxRange(range) <= storage.length {
            let color = range == highlights.current ? NSColor.systemOrange.withAlphaComponent(0.68)
                : NSColor.systemYellow.withAlphaComponent(0.33)
            layout.addTemporaryAttribute(.backgroundColor, value: color, forCharacterRange: range)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: HelpLinkTextView, context: Context) -> CGSize? {
        let minHeight = ceil(font.ascender - font.descender + font.leading + lineSpacing)
        if let measurement = context.coordinator.tableMeasurement {
            return measurement.size(for: proposal.width, minimumHeight: minHeight)
        }
        let proposed = proposal.width ?? nsView.bounds.width
        let width = (proposed.isFinite && proposed > 0) ? proposed : HelpImageLayout.width
        guard let container = nsView.textContainer, let layout = nsView.layoutManager else {
            return CGSize(width: width, height: font.pointSize)
        }
        container.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
        let used = layout.usedRect(for: container)
        return CGSize(width: width, height: max(ceil(used.maxY), minHeight))
    }

    private static func attributed(
        _ parsed: NSAttributedString,
        font: NSFont,
        color: NSColor,
        lineSpacing: CGFloat,
        alignment: NSTextAlignment
    ) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.alignment = alignment
        paragraph.paragraphSpacing = 0
        paragraph.paragraphSpacingBefore = 0
        let result = NSMutableAttributedString(attributedString: parsed)
        let range = NSRange(location: 0, length: result.length)
        guard range.length > 0 else { return result }
        result.addAttribute(.paragraphStyle, value: paragraph, range: range)
        result.enumerateAttributes(in: range, options: []) { attrs, subrange, _ in
            if attrs[.font] == nil {
                result.addAttribute(.font, value: font, range: subrange)
            }
            if attrs[.link] == nil, attrs[.foregroundColor] == nil {
                result.addAttribute(.foregroundColor, value: color, range: subrange)
            }
        }
        HelpInlineText.embedSymbols(in: result, font: font, color: color)
        return result
    }
}

final class HelpLinkTextView: NSTextView {
    var openAnchor: OpenURLAction?
    var glitchShift: CGFloat = 0

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard glitchShift != 0, selectedRange().length == 0,
              let layout = layoutManager, let container = textContainer,
              let context = NSGraphicsContext.current?.cgContext else { return }

        // 只重绘每行的两条窄带。复用排版后的字形，不改正文、换行和选区。
        let origin = textContainerOrigin
        let shift = glitchShift
        let range = layout.glyphRange(for: container)
        let panel = HelpGlitchBroadcast.panel.cgColor
        let cyan = HelpGlitchBroadcast.cyan.cgColor
        let pink = HelpGlitchBroadcast.pink.cgColor
        layout.enumerateLineFragments(forGlyphRange: range) { line, _, _, glyphs, _ in
            func slice(at fraction: CGFloat, height: CGFloat, dx: CGFloat, tint: CGColor) {
                let y = origin.y + line.minY + (line.height * fraction).rounded()
                let band = CGRect(x: origin.x + line.minX, y: y, width: line.width, height: height)
                guard band.intersects(dirtyRect) else { return }
                context.saveGState()
                context.clip(to: band)
                context.setFillColor(panel)
                context.fill(band)
                context.setShadow(offset: CGSize(width: -dx * 0.65, height: 0), blur: 0, color: tint)
                layout.drawGlyphs(forGlyphRange: glyphs, at: CGPoint(x: origin.x + dx, y: origin.y))
                context.restoreGState()
            }
            slice(at: 0.32 + shift / 80, height: 3, dx: shift, tint: cyan)
            slice(at: 0.67 - shift / 100, height: 2, dx: -shift * 0.75, tint: pink)
        }
    }

    override func clicked(onLink link: Any, at charIndex: Int) {
        let reference = (link as? URL)?.relativeString ?? (link as? String)
        if let reference, reference.hasPrefix("#"), let url = URL(string: reference) {
            openAnchor?(url)
            return
        }
        super.clicked(onLink: link, at: charIndex)
    }

    override func scrollWheel(with event: NSEvent) {
        nextResponder?.scrollWheel(with: event)
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        guard let storage = textStorage, let layout = layoutManager, let container = textContainer else { return }
        let full = NSRange(location: 0, length: storage.length)
        storage.enumerateAttribute(.link, in: full) { value, range, _ in
            guard value != nil else { return }
            let glyphs = layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            layout.enumerateEnclosingRects(
                forGlyphRange: glyphs,
                withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                in: container
            ) { rect, _ in
                self.addCursorRect(rect, cursor: .pointingHand)
            }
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

private struct HelpRadioCard: View {
    let transcript: HelpMarkdownText

    private let cyan = Color(red: 0.22, green: 0.93, blue: 0.98)
    private let panel = Panel(cut: 16)

    private struct Panel: Shape {
        let cut: CGFloat

        func path(in rect: CGRect) -> Path {
            let inset = min(cut, rect.width / 2, rect.height / 2)
            var path = Path()
            path.addLines([
                CGPoint(x: rect.minX, y: rect.minY),
                CGPoint(x: rect.maxX - inset, y: rect.minY),
                CGPoint(x: rect.maxX, y: rect.minY + inset),
                CGPoint(x: rect.maxX, y: rect.maxY),
                CGPoint(x: rect.minX + inset, y: rect.maxY),
                CGPoint(x: rect.minX, y: rect.maxY - inset)
            ])
            path.closeSubpath()
            return path
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 12) {
                HStack(spacing: 7) {
                    Image(systemName: HelpCalloutKind.radio.symbol)
                    Text(verbatim: "NIGATE FM").tracking(1.3)
                }
                .font(.system(size: 13, weight: .black, design: .monospaced))
                .foregroundStyle(.black)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(HelpCalloutKind.radio.tint, in: Panel(cut: 6))
                .fixedSize()

                waveform

                HStack(spacing: 6) {
                    Circle().frame(width: 7, height: 7)
                    Text(verbatim: "ON AIR").tracking(1)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                }
                .foregroundStyle(Color(red: 1, green: 0.36, blue: 0.42))
                .fixedSize()
            }
            .accessibilityHidden(true)

            transcript.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 20)
        .padding(.top, 15)
        .padding(.bottom, 19)
        .background(LinearGradient(
            colors: [Color(red: 0.04, green: 0.12, blue: 0.17), Color(red: 0.05, green: 0.04, blue: 0.10)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        ), in: panel)
        .overlay {
            panel.stroke(cyan.opacity(0.6), lineWidth: 1).allowsHitTesting(false)
        }
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 4) {
                ForEach(0..<3) { _ in
                    Rectangle().frame(width: 5, height: 3)
                }
                Rectangle().frame(width: 44, height: 3)
            }
            .foregroundStyle(HelpCalloutKind.radio.tint)
            .padding(.trailing, 20)
            .accessibilityHidden(true)
        }
        .environment(\.colorScheme, .dark)
    }

    // 波形只占台标与状态之间的剩余宽度，不随时间刷新。
    private var waveform: some View {
        Canvas { context, size in
            let levels: [CGFloat] = [2, 4, 3, 7, 12, 5, 9, 4, 2, 3, 6, 3, 5, 9, 14, 20, 12, 6, 10, 5, 2, 4, 2]
            var bars = Path()
            for index in 0..<Int(size.width / 4) {
                let height = levels[index % levels.count]
                bars.addRect(CGRect(x: CGFloat(index) * 4, y: (size.height - height) / 2, width: 2, height: height))
            }
            context.fill(bars, with: .color(cyan))
        }
        .frame(height: 22)
    }
}

private extension HelpCalloutKind {
    var symbol: String {
        switch self {
        case .radio: "antenna.radiowaves.left.and.right"
        case .tip: "lightbulb"
        case .important: "exclamationmark.circle"
        case .warning, .caution: "exclamationmark.triangle"
        case .note: "info.circle"
        }
    }

    var tint: Color {
        switch self {
        case .radio: Color(red: 0.98, green: 0.97, blue: 0.10)
        case .tip: .green
        case .important: .orange
        case .warning, .caution: .red
        case .note: .accentColor
        }
    }
}
