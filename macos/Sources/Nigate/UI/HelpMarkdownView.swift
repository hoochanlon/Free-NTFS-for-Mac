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

    fileprivate static let samuraiEmblem = "images/cyberpunk2027/2027-02.jpg"
    fileprivate static let towerPhoto = "images/cyberpunk2027/2027-11.jpg"
    fileprivate static let cyberpsychosis = "images/cyberpunk2027/2027-17.jpg"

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

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 13) {
            ForEach(blocks) { block in
                HelpBlockView(block: block, results: results, activeMatch: activeMatch, anchor: anchors[block.id])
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
    }
}

private struct HelpImageCarousel: View {
    let slides: [HelpSlide]
    let blockID: Int
    let results: HelpSearchResults
    let activeMatch: HelpSearchMatch?
    var flashback = false
    @State private var selection = 0
    @State private var previewURL: URL?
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
                let zoomLabel = L10n.t("help.zoomImage")
                HStack(spacing: 12) {
                    arrow(-1, symbol: "chevron.left", label: L10n.t("help.previousImage"))
                    pageDots
                    arrow(1, symbol: "chevron.right", label: L10n.t("help.nextImage"))
                    if urls.indices.contains(selection), let url = urls[selection] {
                        Button { previewURL = url } label: {
                            Image(systemName: "plus.magnifyingglass").frame(width: 20, height: 20)
                        }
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
                                .allowsHitTesting(index == selection)
                                .opacity(index == selection ? 1 : 0)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: selection)
                .quickLookPreview($previewURL, in: urls.compactMap { $0 })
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

private struct HelpGridThumbnail<Content: View>: View {
    let image: Content
    let alt: String
    let preview: () -> Void
    @State private var hovering = false

    var body: some View {
        let zoomLabel = Text(verbatim: L10n.t("help.zoomImage"))
        Button(action: preview) {
            image
                .allowsHitTesting(false) // GIF 的 NSImageView 也由外层按钮接收点击。
                .overlay(alignment: .topTrailing) {
                    if hovering {
                        Image(systemName: "plus.magnifyingglass")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(.black.opacity(0.6), in: Circle())
                            .padding(5)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .linkPointer()
        .accessibilityLabel(zoomLabel)
        .accessibilityValue(Text(verbatim: alt))
    }
}

/// 只在换句、悬停和暂停状态变化时计时，不需要逐帧刷新。
struct HelpGlitchPlayback {
    static let interval: Duration = .milliseconds(1800)
    static let hoverLimit: Duration = .milliseconds(600)
    private(set) var beat = 0
    private var remaining = interval
    private var hoverBudget = hoverLimit
    private var hovering = false
    private var startedAt: ContinuousClock.Instant?

    var holding: Bool { hovering && hoverBudget > .zero }
    var deadline: ContinuousClock.Instant? {
        startedAt.map { $0 + (holding ? hoverBudget : remaining) }
    }

    mutating func setSuspended(_ suspended: Bool, at now: ContinuousClock.Instant = .now) {
        update(at: now)
        startedAt = suspended ? nil : now
    }

    mutating func setHovering(_ inside: Bool, at now: ContinuousClock.Instant = .now) {
        update(at: now)
        hovering = inside
    }

    mutating func update(at now: ContinuousClock.Instant = .now) {
        guard let start = startedAt else { return }
        var elapsed = start.duration(to: now)
        startedAt = now
        if holding {
            let held = min(elapsed, hoverBudget)
            hoverBudget -= held
            elapsed -= held
        }
        remaining -= elapsed
        if remaining <= .zero { advance() }
    }

    mutating func advance() {
        beat += 1
        remaining = Self.interval
        // 鼠标一直停在气泡上时，下一句不再自动暂停。
        hoverBudget = hovering ? .zero : Self.hoverLimit
    }
}

/// 两个气泡共用节拍，悬停只短暂留句，搜索时仍固定在命中行。
private struct HelpChatRows<Row: View>: View {
    let messages: [HelpChatMessage]
    let blockID: Int
    let searching: Bool
    @ViewBuilder let row: (HelpChatMessage, Int, Bool) -> Row

    @Environment(\.controlActiveState) private var activeState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playback = HelpGlitchPlayback()

    var body: some View {
        let cycles = messages.contains { $0.isGlitchBubble && $0.text.contains("\n") }
        let suspended = searching || activeState == .inactive || reduceMotion
        let paused = (cycles && suspended) || playback.holding
        let rows = VStack(spacing: 8) {
            ForEach(messages) { message in
                let content = row(message, playback.beat, paused)
                Group {
                    if message.isGlitchBubble {
                        let isRight = message.role == .glitchRight
                        // 先限定悬停区域，再撑满行宽，避免留白也让两边停顿。
                        content
                            .onHover { playback.setHovering($0) }
                            .padding(isRight ? .leading : .trailing, 40)
                            .frame(maxWidth: .infinity, alignment: isRight ? .trailing : .leading)
                    } else {
                        content
                    }
                }
                .id(HelpScrollTarget.fragment(blockID, .item(message.id)))
            }
        }
        if !cycles {
            rows
        } else if reduceMotion {
            // 关闭动效时可手动切句，避免一直停在开场乱码。
            rows.onTapGesture { if !searching { playback.advance() } }
        } else {
            let deadline = playback.deadline
            rows
                .onChange(of: suspended, initial: true) { _, value in
                    playback.setSuspended(value)
                }
                .onDisappear {
                    playback.setSuspended(true)
                    playback.setHovering(false)
                }
                .task(id: deadline) {
                    guard let deadline else { return }
                    do {
                        try await ContinuousClock().sleep(until: deadline)
                        try Task.checkCancellation()
                        playback.update()
                    } catch { return }
                }
        }
    }
}

private struct HelpBlockView: View {
    let block: HelpBlock
    let results: HelpSearchResults
    let activeMatch: HelpSearchMatch?
    let anchor: String?
    @State private var gridPreviewURL: URL?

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
            HelpImageCarousel(slides: slides, blockID: block.id, results: results, activeMatch: activeMatch)
        case let .flashbackCarousel(slides):
            VStack(spacing: 4) {
                HelpImageCarousel(slides: slides, blockID: block.id, results: results, activeMatch: activeMatch, flashback: true)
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
        let lines = stanzas.flatMap { $0.text.split(separator: "\n") }
        let longestLine = lines.reduce(CGFloat.zero) { width, line in
            max(width, (String(line) as NSString).size(withAttributes: [.font: font]).width)
        }
        let creditWidth = (attribution as NSString).size(withAttributes: [.font: creditFont]).width
        let columnWidth = max(size * 19, ceil(max(longestLine, creditWidth)) + 1)
        let rule = Rectangle().fill(Color.secondary.opacity(0.3)).frame(height: 1)
        return VStack(spacing: 22) {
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
                    alignment: isMultiStanza ? .center : .left,
                    highlights: highlights(stanza.part), isLiteral: true
                )
                .frame(maxWidth: columnWidth)
                .id(HelpScrollTarget.fragment(block.id, stanza.part))
            }
            HelpMarkdownText(
                source: attribution, font: creditFont, color: .secondaryLabelColor,
                alignment: isMultiStanza ? .center : .right,
                highlights: highlights(.item(0)), isLiteral: true
            )
            .frame(maxWidth: columnWidth)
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
            if let effect = block.headingEffect {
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

    private struct RowImage: Identifiable {
        let id: Int
        let url: URL
        let image: NSImage
        var ratio: CGFloat { image.size.width / image.size.height }
    }

    private func imageGroup(_ slides: [HelpSlide], grid: Bool) -> some View {
        let images = slides.indices.compactMap { index -> RowImage? in
            guard let url = HelpImageLayout.url(for: slides[index].name),
                  let image = NSImage(contentsOf: url), image.size.width > 0, image.size.height > 0 else { return nil }
            return RowImage(id: index, url: url, image: image)
        }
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
                let gallery = GeometryReader { geometry in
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
                                            gridPreviewURL = item.url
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
                if grid {
                    gallery.quickLookPreview($gridPreviewURL, in: images.map(\.url))
                } else {
                    gallery
                }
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
            let part = HelpTextPart.item(index)
            imageCaption(caption, part: part, isLiteral: false)
                .id(HelpScrollTarget.fragment(block.id, part))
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
            BroadcastSignal(cyan: cyan)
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

    private struct BroadcastSignal: View {
        let cyan: Color
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.controlActiveState) private var activeState
        @State private var isVisible = false

        private static let levels: [CGFloat] = [2, 4, 3, 7, 12, 5, 9, 4, 2, 3, 6, 3, 5, 9, 14, 20, 12, 6, 10, 5, 2, 4, 2]

        var body: some View {
            let animate = isVisible && !reduceMotion && activeState != .inactive
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animate)) { timeline in
                let time = animate ? timeline.date.timeIntervalSince1970 : 0
                let period = 1.6
                let phase = time.truncatingRemainder(dividingBy: period) / period
                HStack(spacing: 12) {
                    stationBadge(phase: phase, animate: animate)
                    waveform(offset: CGFloat(time * 14), animate: animate)
                        .frame(height: 22)
                    onAir(phase: phase)
                }
            }
            .onGeometryChange(for: Bool.self) { proxy in
                guard let viewport = proxy.bounds(of: .scrollView) else { return true }
                return viewport.intersects(CGRect(origin: .zero, size: proxy.size))
            } action: { isVisible = $0 }
        }

        private func stationBadge(phase: Double, animate: Bool) -> some View {
            // 与红点共用周期：天线常亮，内外两层信号弧依次点亮，暂停时显示完整图标。
            let strength = animate ? (phase < 0.2 ? 0.0 : phase < 0.45 ? 0.4 : 1.0) : 1.0
            return HStack(spacing: 7) {
                Image(systemName: HelpCalloutKind.radio.symbol, variableValue: strength)
                    .animation(animate ? .easeInOut(duration: 0.15) : nil, value: strength)
                Text(verbatim: "NIGATE FM").tracking(1.3)
            }
            .font(.system(size: 13, weight: .black, design: .monospaced))
            .foregroundStyle(.black)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(HelpCalloutKind.radio.tint, in: Panel(cut: 6))
            .fixedSize()
        }

        private func onAir(phase: Double) -> some View {
            // 红点最亮时发出一圈波纹；暂停时相位为零，保持原来的常亮状态。
            let pulse = (1 + cos(phase * 2 * .pi)) / 2
            let ripple = sqrt(phase)
            let diameter = CGFloat(7 + 10 * ripple)
            return HStack(spacing: 6) {
                Circle()
                    .frame(width: 7, height: 7)
                    .opacity(0.3 + 0.7 * pulse)
                    .background {
                        Circle()
                            .stroke(lineWidth: 1)
                            .frame(width: diameter, height: diameter)
                            .opacity(0.7 * sin(ripple * .pi))
                    }
                Text(verbatim: "ON AIR").tracking(1)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .opacity(0.85 + 0.15 * pulse)
            }
            .foregroundStyle(Color(red: 1, green: 0.36, blue: 0.42))
            .fixedSize()
        }

        private func waveform(offset: CGFloat, animate: Bool) -> some View {
            let levels = Self.levels
            return Canvas { context, size in
                var bars = Path()
                for index in 0..<Int(size.width / 4) {
                    // 固定柱子的位置，插值采样让波峰向左流动，缓慢改变每组波峰的强弱。
                    let position = CGFloat(index) + offset
                    let sample = Int(position) % levels.count
                    let next = levels[(sample + 1) % levels.count]
                    let level = levels[sample] + (next - levels[sample]) * (position - floor(position))
                    let gain = animate ? 0.8 + 0.3 * sin(position * 0.17) : 1
                    let height = max(2, level * gain)
                    bars.addRect(CGRect(x: CGFloat(index) * 4, y: (size.height - height) / 2, width: 2, height: height))
                }
                context.fill(bars, with: .color(cyan))
            }
        }
    }
}

extension HelpCalloutKind {
    fileprivate var symbol: String {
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
