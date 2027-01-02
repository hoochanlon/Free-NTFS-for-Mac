import SwiftUI
import AppKit

enum HelpScrollTarget: Hashable {
    case block(Int)
    case fragment(Int, HelpTextPart)
}

private extension HelpBlock {
    var scrollTarget: HelpScrollTarget { .block(id) }
}

/// 目录开合时只保留阅读线附近的一个块，不用旧文档的绝对滚动距离。
struct HelpReadingPosition: Equatable {
    let blockID: Int
    var anchorY: CGFloat = 0

    static func visible(_ id: Int, height: CGFloat, viewport: CGRect) -> Self? {
        let top = -viewport.minY
        let pin = HelpMarkdownIndex.readingPin(for: viewport.height)
        guard viewport.height > 0, height > 0, top.isFinite, top <= pin,
              top >= -1 || top + height > pin else { return nil }
        // scrollTo 把块和视口的同一比例对齐：top = (视口高 - 块高) × anchorY。
        // 对高于视口的长列表，这个比例也是已滚过的进度。
        let span = viewport.height - height
        let y = span == 0 ? 0 : min(1, max(0, top / span))
        return Self(blockID: id, anchorY: y)
    }
}

enum HelpReadingPositionKey: PreferenceKey {
    static var defaultValue: HelpReadingPosition? { nil }

    static func reduce(value: inout HelpReadingPosition?, nextValue: () -> HelpReadingPosition?) {
        // 优先保留视口顶端的完整块，避免下方卡片换行变化把标题挤出视口。
        if value == nil { value = nextValue() }
    }
}

/// 只跟踪最后一个越线标题和紧随其后的预告，不为每段正文保存滚动坐标。
enum HelpVisibleBlockKey: PreferenceKey {
    struct Preview: Equatable {
        let headingID: Int
        let progress: CGFloat
    }

    struct Candidate: Equatable {
        let headingID: Int
        var passed = false
        var preview: Preview?
    }

    static var defaultValue: Candidate? { nil }

    static func heading(_ id: Int, minY: CGFloat, viewportHeight: CGFloat, isActive: Bool = false) -> Candidate? {
        guard minY.isFinite, viewportHeight.isFinite, viewportHeight > 0 else { return nil }
        let pin = HelpMarkdownIndex.readingPin(for: viewportHeight)
        // 上滚时多留 6pt，避免触控板在切换线附近微动时反复切换。
        if minY <= pin + (isActive ? 6 : 0) {
            return Candidate(headingID: id, passed: true)
        }
        let start = viewportHeight * 0.65
        guard minY <= start else { return Candidate(headingID: id) }
        // 仅在预告区间分档更新，档位间由目录行平滑过渡。
        let progress = ((start - minY) / (start - pin) * 24).rounded() / 24
        return Candidate(headingID: id, preview: Preview(headingID: id, progress: progress))
    }

    static func documentEnd(_ id: Int, height: CGFloat, viewport: CGRect) -> Candidate? {
        // 很短的末节可能始终到不了阅读线。整篇无需滚动时则保留正常选中逻辑。
        guard viewport.height > 0, height > viewport.height, viewport.maxY >= height - 1 else { return nil }
        return Candidate(headingID: id, passed: true)
    }

    static func reduce(value: inout Candidate?, nextValue: () -> Candidate?) {
        // 标题已离开懒加载窗口时，以首个已加载块所属章节兜底。
        guard let next = nextValue() else { return }
        if value == nil || next.passed {
            value = next
        } else if value?.preview == nil {
            value?.preview = next.preview
        }
    }
}

enum HelpImageLayout {
    static let width: CGFloat = 520
    static let filmWidth: CGFloat = 600
    static let flashbackAspectRatio: CGFloat = 2

    static let samuraiEmblem = "cyberpunk2027/figures/samurai/emblem.jpg"
    static let towerPhoto = "cyberpunk2027/figures/street-reality/tower.jpg"

    static func url(for name: String) -> URL? {
        let file = URL(fileURLWithPath: name).lastPathComponent
        return L10n.resource("Help/\(name)")
            ?? L10n.resource("Help/images/\(file)")
            ?? L10n.resource(name)
    }

    // 每行最多三张。四图宫格让末张对照图独占一行，其余宫格尽量均分。
    static func gridRows(for count: Int) -> [Range<Int>] {
        guard count >= 3 else { return [0..<count] }
        if count == 4 { return [0..<3, 3..<4] }
        let rowCount = max(2, (count + 2) / 3)
        let perRow = count / rowCount
        let extra = count % rowCount
        return (0..<rowCount).map { row in
            let start = row * perRow + min(row, extra)
            let length = perRow + (row < extra ? 1 : 0)
            return start..<(start + length)
        }
    }

    static func previewImage(named name: String, id: Int, note: String?, prepared: NSImage? = nil) -> HelpPreviewImage? {
        guard let url = url(for: name), let image = prepared ?? NSImage(contentsOf: url),
              image.size.width > 0, image.size.height > 0 else { return nil }
        return HelpPreviewImage(id: id, url: url, image: image, previewNote: note)
    }

    static func previewImages(_ slides: [HelpSlide], prepared: [String: NSImage] = [:]) -> [HelpPreviewImage] {
        slides.enumerated().compactMap { index, slide in
            previewImage(named: slide.name, id: index, note: slide.previewNote, prepared: prepared[slide.name])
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

struct HelpMarkdownView: View {
    private static let textWidth: CGFloat = 740
    private static let horizontalPadding: CGFloat = 34
    static let maximumWidth = textWidth + 2 * horizontalPadding

    let blocks: [HelpBlock]
    var headingIDs: [Int: Int] = [:]
    var navigation: HelpOutlineNavigation?
    let results: HelpSearchResults
    let activeMatch: HelpSearchMatch?
    var anchors = HelpHeadingAnchors()
    var downloadCard: HelpContentPack?
    @State private var selection = HelpTextSelection()
    @State private var preview = HelpImagePreview.Presenter()
    @State private var introImages = HelpIntroImages()
    @State private var window = HelpDocumentWindow()

    // 图例小标题仍是可搜索的普通段落，组间距为 13 + 8 pt。
    private func legendTitleSpacing(for block: HelpBlock) -> CGFloat {
        guard case .paragraph = block.content, blocks.indices.contains(block.id + 1),
              case .iconLegend = blocks[block.id + 1].content else { return 0 }
        return 8
    }

    var body: some View {
        let rows = window.rows(for: blocks)
        VStack(alignment: .leading, spacing: HelpDocumentWindow.spacing) {
            ForEach(blocks, id: \.scrollTarget) { block in
                let previous = blocks.indices.contains(block.id - 1) ? blocks[block.id - 1].paragraphEffect : nil
                HelpDocumentRow(row: rows[block.id], eager: activeMatch?.blockID == block.id,
                                headingID: headingIDs[block.id], navigation: navigation,
                                selection: selection, spacing: legendTitleSpacing(for: block),
                                content: HelpBlockView(block: block, previousEffect: previous, results: results,
                                                       activeMatch: activeMatch, anchor: anchors[block.id], preview: preview))
                    .id(block.scrollTarget)
            }
            if let downloadCard { HelpContentPackCard(pack: downloadCard) }
        }
        .onGeometryChange(for: HelpDocumentWindow.Geometry.self) {
            .init(viewport: $0.bounds(of: .scrollView), height: $0.size.height)
        } action: { geometry in
            window.update(geometry.viewport)
        }
        .frame(maxWidth: Self.textWidth, alignment: .leading)
        .padding(.horizontal, Self.horizontalPadding)
        .padding(.top, 22)
        .padding(.bottom, 40)
        .frame(maxWidth: .infinity)
        .background {
            PreviewHost(preview: preview).frame(width: 0, height: 0)
        }
        .overlay {
            if let last = blocks.last, let headingID = headingIDs[last.id] {
                GeometryReader { geo in
                    if let viewport = geo.bounds(of: .scrollView) {
                        Color.clear.preference(
                            key: HelpVisibleBlockKey.self,
                            value: HelpVisibleBlockKey.documentEnd(headingID, height: geo.size.height, viewport: viewport)
                        )
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .environment(\.helpIntroImages, introImages)
        .task(id: blocks.isEmpty ? nil : L10n.language, priority: .utility) {
            await introImages.prepare(HelpIntroImages.names(in: blocks))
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

/// 整篇只观察一次视口。保留每块的滚动锚点和实测高度，只在进入缓冲区时
/// 创建正文控件，避免一张高图改变其余几百块的估高。
private final class HelpDocumentWindow {
    static let spacing: CGFloat = 13

    struct Geometry: Equatable {
        let viewport: CGRect?
        let height: CGFloat
    }

    @Observable final class Row {
        var mounted = false
        @ObservationIgnored var height: CGFloat

        init(_ block: HelpBlock) { height = block.estimatedHeight }
    }

    private var ordered: [Row] = []
    private var byID: [Int: Row] = [:]
    private var loaded = 0..<0

    func rows(for blocks: [HelpBlock]) -> [Int: Row] {
        if ordered.count != blocks.count {
            ordered = blocks.map(Row.init)
            byID = Dictionary(uniqueKeysWithValues: zip(blocks.map(\.id), ordered))
            loaded = 0..<0
        }
        return byID
    }

    func update(_ viewport: CGRect?) {
        let buffer = viewport?.height ?? 0
        let top = (viewport?.minY ?? 0) - buffer * 0.6
        let bottom = (viewport?.maxY ?? .infinity) + buffer * 0.8
        var y: CGFloat = 0, first = 0, end = 0
        for row in ordered {
            if y > bottom { break }
            y += row.height
            end += 1
            if y < top { first = end }
            y += Self.spacing
        }
        let next = first..<end
        guard loaded != next else { return }
        for index in loaded where !next.contains(index) { ordered[index].mounted = false }
        for index in next where !loaded.contains(index) { ordered[index].mounted = true }
        loaded = next
    }
}

private struct HelpDocumentRow: View {
    let row: HelpDocumentWindow.Row?
    let eager: Bool
    let headingID: Int?
    let navigation: HelpOutlineNavigation?
    let selection: HelpTextSelection
    let spacing: CGFloat
    let content: HelpBlockView

    var body: some View {
        if let row, !row.mounted && !eager {
            Color.clear.frame(height: row.height).accessibilityHidden(true)
        } else {
            content
                .environment(\.helpSelectionBlock, HelpSelectionBlock(selection: selection, id: content.block.id))
                .padding(.top, spacing)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { HelpBlockTracking(id: content.block.id, headingID: headingID, navigation: navigation) }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { row?.height = $0 }
        }
    }
}

private struct HelpBlockTracking: View {
    let id: Int
    let headingID: Int?
    let navigation: HelpOutlineNavigation?

    var body: some View {
        GeometryReader { geo in
            if let viewport = geo.bounds(of: .scrollView) {
                Color.clear.preference(
                    key: HelpReadingPositionKey.self,
                    value: HelpReadingPosition.visible(id, height: geo.size.height, viewport: viewport)
                )
                if let headingID {
                    Color.clear.preference(
                        key: HelpVisibleBlockKey.self,
                        value: headingID == id ? HelpVisibleBlockKey.heading(
                            headingID, minY: -viewport.minY, viewportHeight: viewport.height,
                            isActive: navigation?.activeHeadingID == id
                        ) : .init(headingID: headingID)
                    )
                }
            }
        }
    }
}

private extension HelpBlock {
    // 只为尚未排版的块预留空间，不读取图片或创建 TextKit 对象。
    var estimatedHeight: CGFloat {
        switch content {
        case .heading(let level, _): return level == 2 ? 48 : 32
        case .paragraph where paragraphEffect == .shatter: return 300
        case .paragraph(let text): return 22 * ceil(CGFloat(max(1, text.utf8.count)) / 135)
        case .list(let items):
            return items.reduce(CGFloat.zero) { height, item in
                height + 10 + 22 * ceil(CGFloat(max(1, item.text.utf8.count)) / 120)
            }
        case .iconLegend(let legend): return 28 + (legend.style == .grid ? 12 : 32) * CGFloat(legend.entries.count)
        case .code(_, let source): return 58 + 18 * CGFloat(source.split(separator: "\n").count)
        case .table(let rows): return 40 * CGFloat(rows.count)
        case .chat(let messages): return 46 * CGFloat(messages.count)
        case .image: return 400
        case .carousel: return 500
        case .imageGrid(let slides): return 245 * CGFloat(HelpImageLayout.gridRows(for: slides.count).count)
        case .imageRow: return 190
        case .poem(let text, _): return 115 + 24 * CGFloat(text.split(separator: "\n", omittingEmptySubsequences: false).count)
        case .monologue: return 250
        case .video: return HelpImageLayout.filmWidth * 9 / 16 + 56
        case .callout(.radio, _), .rustyDream, .stayAtYourHouse: return 440
        case .authorNote, .callout: return 100
        default: return 260
        }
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

struct HelpRadioViewingList: View {
    let blockID: Int
    let title: String
    let links: String
    let titleHighlights: HelpTextHighlights
    let linkHighlights: HelpTextHighlights
    @State private var expanded = false

    // 胶片图标只跟随标题行居中，不受展开后链接列表高度的影响。
    private enum HeaderCenter: AlignmentID {
        static func defaultValue(in dimensions: ViewDimensions) -> CGFloat {
            dimensions[VerticalAlignment.center]
        }
    }

    var body: some View {
        let font = NSFont.preferredFont(forTextStyle: .callout)
        let count = links.split(separator: "\n").count
        let headerCenter = VerticalAlignment(HeaderCenter.self)
        HStack(alignment: headerCenter, spacing: 6) {
            Image(systemName: "film")
                .frame(width: font.pointSize * 1.5)
                .accessibilityHidden(true)
            DisclosureGroup(isExpanded: $expanded) {
                HelpMarkdownText(
                    source: links, font: font, color: .secondaryLabelColor, lineSpacing: 3,
                    paragraphSpacing: 4, alignsLinkList: true, highlights: linkHighlights
                )
                .padding(.top, 4)
            } label: {
                HStack(spacing: 5) {
                    HelpMarkdownText(
                        source: title, font: font, color: .secondaryLabelColor,
                        reportsIdealWidth: true, allowsSelection: false, highlights: titleHighlights
                    )
                    .fixedSize()
                    .allowsHitTesting(false)
                    Text(verbatim: "(\(count))")
                }
                .alignmentGuide(headerCenter) { $0[VerticalAlignment.center] }
                .contentShape(Rectangle())
                .onTapGesture { expanded.toggle() }
                .accessibilityLabel(Text(verbatim: "\(title) (\(count))"))
                .id(HelpScrollTarget.fragment(blockID, .item(1)))
            }
        }
        .font(Font(font))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 4)
        .id(HelpScrollTarget.fragment(blockID, .item(2)))
        .onChange(of: linkHighlights.current, initial: true) { _, match in
            if match != nil { expanded = true }
        }
    }
}

private struct HelpBlockView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.helpIntroImages) private var introImages
    @Environment(HelpGuideAudio.self) private var audio: HelpGuideAudio?
    let block: HelpBlock
    let previousEffect: HelpBlock.ParagraphEffect?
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
            let centered = block.paragraphEffect == .centered
            let paragraph = HelpMarkdownText(
                source: value, font: bodyFont, lineSpacing: 5,
                alignment: centered ? .center : .left, highlights: highlights()
            )
            .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
            if block.paragraphEffect == .poemIntro {
                poemIntro(value)
            } else if block.paragraphEffect == .glitchKeywords {
                HelpGlitchKeywords(source: value, fontSize: bodyFont.pointSize, highlights: highlights())
            } else if block.paragraphEffect == .shatter {
                VStack(spacing: 8) {
                    HelpShatterTitle(source: value, highlights: highlights(), intro: block.shatterIntro)
                    figureCaption(at: 0)
                }
            } else if block.revealOnHover {
                paragraph.modifier(HelpHoverReveal(isSearchTarget: activeMatch?.blockID == block.id))
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    if block.footnoteGroups.isEmpty {
                        paragraph
                    } else {
                        footnote(value, paragraphFont: bodyFont)
                    }
                    if let reading = block.furtherReading {
                        VStack(alignment: .leading, spacing: 3) {
                            iconCaption(reading, symbol: "book", part: .item(0))
                            if let viewing = block.furtherViewing {
                                iconCaption(viewing, symbol: "film", part: .item(1))
                            }
                        }
                    }
                }
            }
        case let .iconLegend(legend):
            HelpIconLegendView(legend: legend, blockID: block.id, font: bodyFont, highlights: highlights)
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
            HelpMonologueCard(
                monologue: monologue, blockID: block.id, font: bodyFont,
                literaryFont: literaryFont(size: bodyFont.pointSize + 2),
                originalHighlights: highlights(), attributionHighlights: highlights(.item(0))
            )
            .padding(.vertical, 6)
        case let .video(name):
            VStack(spacing: 8) {
                if let url = L10n.resource("Help/\(name)") {
                    HelpVideoView(url: url).id(url)
                }
                figureCaption(at: 0)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        case let .poem(text, attribution):
            poem(text, attribution: attribution)
        case let .authorNote(text, dateline):
            authorNote(text, dateline: dateline)
        case let .memoir(paragraphs):
            memoir(paragraphs)
        case let .advisory(advisory):
            HelpAdvisoryCard(advisory: advisory, blockID: block.id, font: bodyFont, highlights: highlights)
        case let .callout(.radio, value):
            VStack(alignment: .leading, spacing: 8) {
                HelpRadioCard(transcript: HelpMarkdownText(
                    source: value, font: bodyFont, color: NSColor(white: 0.94, alpha: 1),
                    lineSpacing: 5, alignment: .natural, highlights: highlights()
                ))
                if let credit = block.radioCredit {
                    iconCaption(credit, symbol: HelpCalloutKind.radio.symbol, part: .item(0))
                }
                if let list = block.radioViewingList {
                    HelpRadioViewingList(
                        blockID: block.id, title: list.title, links: list.links,
                        titleHighlights: highlights(.item(1)), linkHighlights: highlights(.item(2))
                    )
                } else if let viewing = block.furtherViewing {
                    iconCaption(viewing, symbol: "film", part: .item(1))
                }
            }
        case let .newsprint(paragraphs):
            HelpNewsprint(paragraphs: paragraphs, blockID: block.id,
                          font: literaryFont(size: max(16, bodyFont.pointSize)), highlights: highlights)
                .padding(.top, 11) // 连同列表间距和图注下方留白，共 28 pt。
        case let .blackwall(paragraphs):
            VStack(spacing: 8) {
                HelpBlackwallCard(paragraphs: paragraphs, blockID: block.id, font: bodyFont, highlights: highlights)
                figureCaption(at: paragraphs.count)
            }
        case let .callout(kind, value):
            callout(kind: kind, text: value)
        case .stayAtYourHouse, .rustyDream:
            VStack(spacing: 8) {
                if let audio {
                    if case let .stayAtYourHouse(epilogue) = block.content {
                        HelpStayAtYourHouseCard(player: audio.stayAtYourHouse, epilogue: epilogue)
                    } else {
                        HelpLyricsCard(player: audio.song)
                    }
                }
                figureCaption(at: 0)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
        case let .chat(messages):
            let matches = results.ranges[block.id]
            let searchingMessages = messages.contains { matches?[.item($0.id)] != nil }
            VStack(spacing: 8) {
                HelpChatRows(messages: messages, blockID: block.id, searching: searchingMessages) {
                    message, beat, paused in
                    chatRow(message, beat: beat, paused: paused)
                }
                figureCaption(at: messages.count)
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

    private func literaryFont(size: CGFloat) -> NSFont {
        let fontName: String = switch L10n.language {
        case .system, .zhCN: "Songti SC"
        case .zhTW: "Songti TC"
        case .ja: "HiraMinProN-W3"
        case .ko: "AppleMyungjo"
        default: "Georgia"
        }
        return NSFont(name: fontName, size: size) ?? .systemFont(ofSize: size)
    }

    private func poemIntro(_ text: String) -> some View {
        HelpMarkdownText(
            source: text, font: literaryFont(size: max(16, bodyFont.pointSize)),
            lineSpacing: 8, alignment: .center, tracking: 0.6, highlights: highlights()
        )
        .frame(maxWidth: HelpImageLayout.width)
        .frame(maxWidth: .infinity)
        .padding(.top, 15)
    }

    private func authorNote(_ text: String, dateline: String) -> some View {
        let size = bodyFont.pointSize
        let paper = colorScheme == .dark
            ? Color(red: 0.19, green: 0.185, blue: 0.18)
            : Color(red: 0.97, green: 0.965, blue: 0.95)
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return VStack(spacing: 16) {
            HelpMarkdownText(
                source: text, font: literaryFont(size: size + 1), lineSpacing: 6,
                alignment: .left, highlights: highlights(), isLiteral: true
            )
            HelpMarkdownText(
                source: dateline, font: .systemFont(ofSize: size - 1), color: .secondaryLabelColor,
                lineSpacing: 4, alignment: .right, highlights: highlights(.item(0)), isLiteral: true
            )
            .id(HelpScrollTarget.fragment(block.id, .item(0)))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
        .background(paper, in: shape)
        .overlay(shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
    }

    private func memoir(_ paragraphs: [String]) -> some View {
        let ink = colorScheme == .dark ? HelpShatterFrame.rim : HelpShatterFrame.crimson
        let tint = Color(nsColor: HelpShatterFrame.crimson)
        return VStack(alignment: .leading, spacing: 13) {
            ForEach(paragraphs.indices, id: \.self) { index in
                let part = HelpTextPart.item(index)
                HelpMarkdownText(
                    source: paragraphs[index], font: bodyFont, lineSpacing: 5,
                    highlights: highlights(part), emphasisColor: ink
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, index > 0 && index == paragraphs.count - 1 ? 5 : 0)
                .id(HelpScrollTarget.fragment(block.id, part))
            }
        }
        .padding(16)
        .background {
            LinearGradient(colors: [tint.opacity(colorScheme == .dark ? 0.08 : 0.04), tint.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
                .overlay(alignment: .leading) {
                    Color(nsColor: HelpShatterFrame.blood).opacity(0.65).frame(width: 2.5)
                }
                .accessibilityHidden(true)
        }
    }

    private func poem(_ text: String, attribution: String) -> some View {
        let size = bodyFont.pointSize
        let creditFont = NSFont.systemFont(ofSize: size - 1)
        let font = literaryFont(size: size)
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
        .padding(.top, previousEffect == .poemIntro ? 15 : 26)
        .padding(.bottom, 26)
        .frame(maxWidth: .infinity)
    }

    private func iconCaption(_ text: String, symbol: String, part: HelpTextPart) -> some View {
        let font = NSFont.preferredFont(forTextStyle: .callout)
        return HStack(alignment: .top, spacing: 6) {
            Image(systemName: symbol)
                .font(Font(font))
                .frame(width: font.pointSize * 1.5)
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
        let images = HelpImageLayout.previewImages(slides)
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
                                    let slide = slides[item.id]
                                    let frames = slide.crossfadeImages.compactMap { name in
                                        HelpImageLayout.previewImage(named: name, id: item.id, note: slide.previewNote)
                                    }
                                    HelpImageThumbnail(image: thumbnail, alt: accessibilityAlt(slide.alt), crossfadeFrames: frames) { frame in
                                        // 同一格的各帧共用预览位置，不改变前后翻图的顺序。
                                        let current = frame ?? item
                                        preview.present(current, in: images.map { $0.id == item.id ? current : $0 })
                                    }
                                }
                            }
                        }
                    }
                }
                .aspectRatio(width / height, contentMode: .fit)
                .modifier(HelpInlineMediaStyle()) // 只裁整组外缘，保留各图之间的直角接缝。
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
            if let viewing = block.furtherReading {
                let part = HelpTextPart.item(slides.count + 1)
                imageCaption(viewing, part: part, isLiteral: false)
                    .id(HelpScrollTarget.fragment(block.id, part))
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
            if let url = HelpImageLayout.url(for: name), let nsImage = introImages?.images[name] ?? NSImage(contentsOf: url) {
                Group {
                    if url.lastPathComponent.hasPrefix("yp-") || name == HelpImageLayout.towerPhoto {
                        HelpIllustrationLayout {
                            Image(nsImage: nsImage)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .modifier(HelpInlineMediaStyle())
                        }
                    } else {
                        let size = HelpImageLayout.size(for: nsImage)
                        GeometryReader { geometry in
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
                        .aspectRatio(size.width / size.height, contentMode: .fit)
                        .modifier(HelpInlineMediaStyle())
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
                footnote(caption)
                    .frame(maxWidth: HelpImageLayout.width)
            }
        }
    }

    private func footnote(_ title: String, paragraphFont: NSFont? = nil) -> some View {
        HelpFootnote(
            title: title, groups: block.footnoteGroups,
            titleHighlights: highlights(paragraphFont == nil ? .footnoteTitle : .body),
            highlights: block.footnoteGroups.indices.map { highlights(.footnote($0)) },
            paragraphFont: paragraphFont
        )
        .id(HelpScrollTarget.fragment(block.id, .footnoteTitle))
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
