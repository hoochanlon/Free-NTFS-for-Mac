import SwiftUI
import AppKit

struct HelpPane: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var title = ""
    @State private var blocks: [HelpBlock] = []
    @State private var readingIndex = HelpReadingIndex()
    private var headingIDs: [Int: Int] { readingIndex.headingIDs }
    private var anchors: HelpHeadingAnchors { readingIndex.anchors }
    @State private var navigation = HelpOutlineNavigation()
    @State private var guideLanguage: AppLanguage?
    @State private var isContentsVisible = true
    @State private var videoWindowVisible = false
    // 只有目录开合和书签需要精确坐标，滚动每一帧都写入 @State 会重建整个手册。
    private var readingPosition: HelpReadingPosition? {
        get { viewport.readingPosition }
        nonmutating set { viewport.readingPosition = newValue }
    }
    @State private var searchIndex: HelpSearchIndex?
    @State private var results = HelpSearchResults()
    @State private var selectedMatch = 0

    private var activeMatch: HelpSearchMatch? {
        results.matches.indices.contains(selectedMatch) ? results.matches[selectedMatch] : nil
    }

    @State private var viewport = HelpDocumentViewport()
    @State private var snapshot: HelpDocumentSnapshot?
    @State private var contentsRun: UUID?

    private var motion: HelpContentsMotion {
        HelpContentsMotion(phase: isContentsVisible ? 1 : 0)
    }

    private func setContentsVisible(_ visible: Bool, width: CGFloat, animated: Bool = false) {
        guard visible != isContentsVisible else { return }
        let changesLayout = HelpContentsMotion.columnWidth(in: width, visible: visible)
            != HelpContentsMotion.columnWidth(in: width, visible: isContentsVisible)
        guard animated, !reduceMotion else {
            cancelContentsMotion()
            if changesLayout { navigation.preserveReadingPosition(readingPosition, headingIDs: headingIDs) }
            isContentsVisible = visible
            return
        }

        // 快速反向时复用原来的两层，不截取已经淡出一半的正文。
        if changesLayout, snapshot == nil {
            navigation.preserveReadingPosition(readingPosition, headingIDs: headingIDs)
            if let image = viewport.snapshot() {
                snapshot = HelpDocumentSnapshot(image: image, wasVisible: isContentsVisible,
                                                position: navigation.pendingJump?.position)
            }
        }
        let run = UUID()
        contentsRun = run
        withAnimation(.linear(duration: visible ? 0.36 : 0.32), completionCriteria: .removed) {
            isContentsVisible = visible
        } completion: {
            guard contentsRun == run else { return }
            contentsRun = nil
            if let snapshot, snapshot.wasVisible == visible {
                // 反向返回起点：旧图仍完全可见，先把真实正文恢复到原来的宽度和锚点。
                navigation.preserveReadingPosition(snapshot.position, headingIDs: headingIDs)
                if navigation.pendingJump != nil { return }
            }
            snapshot = nil
        }
    }

    private func cancelContentsMotion() {
        contentsRun = nil
        snapshot = nil
    }

    private func loadGuide() {
        // 使用真实的二级标题，让下载入口也参与目录、搜索及阅读位置定位。
        let markdown: String
        if model.guidePack?.showsCard == true {
            markdown = L10n.helpMarkdown(locale: L10n.language.rawValue, includeSpecial: false)
                + "\n\n## " + L10n.t("dlc.title")
        } else {
            markdown = L10n.helpMarkdown()
        }
        var content = HelpMarkdownParser.parse(markdown)
        if let first = content.first, case let .heading(1, text) = first.content {
            title = HelpInlineText.parse(text).string
            content.removeFirst()
        } else {
            title = L10n.t("help.title")
        }
        let language = L10n.language
        let index = HelpReadingIndex(blocks: content)
        blocks = content
        guideLanguage = language
        readingIndex = index
        navigation = index.restore(model.guideReading.bookmark(for: language),
                                   reference: model.pendingHelpAnchor, outline: HelpMarkdownIndex.outline(in: content))
        model.pendingHelpAnchor = nil
        readingPosition = navigation.pendingJump?.position
        searchIndex = nil
        results = HelpSearchResults()
        selectedMatch = 0
    }

    private func saveReadingPosition() {
        guard let language = guideLanguage, language == L10n.language,
              let bookmark = readingIndex.bookmark(at: readingPosition, navigation: navigation) else { return }
        model.guideReading.update(bookmark, for: language)
    }

    private func find(_ text: String) {
        selectedMatch = 0
        if text.isEmpty {
            results = HelpSearchResults()
            return
        }
        if let match = anchors.resolve(text) {
            results = HelpSearchResults(matches: [match], ranges: [match.blockID: [.body: [match.range]]])
            return
        }
        if searchIndex == nil { searchIndex = HelpSearchIndex(blocks: blocks) }
        results = searchIndex?.search(text) ?? HelpSearchResults()
    }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Button {
                        setContentsVisible(!isContentsVisible, width: geometry.size.width, animated: true)
                    } label: {
                        Image(systemName: "sidebar.left")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(isContentsVisible ? Color.accentColor : .secondary)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.t("help.toggleToc"))

                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    HelpReadingToggle(history: model.guideReading)
                    HelpFindBar(count: results.matches.count, selection: $selectedMatch, find: find)
                        .id(L10n.language)
                        .layoutPriority(1)
                }
                .padding(.horizontal, 18)
                .frame(height: 48)
                Divider()
                readingArea(width: geometry.size.width)
                    // 换语言重新建立滚动视图，不能把上个译本的绝对偏移带到新文档。
                    .id(guideLanguage)
            }
            .onChange(of: geometry.size.width >= 840, initial: true) { _, wide in
                setContentsVisible(wide, width: geometry.size.width)
            }
            .onChange(of: geometry.size) { _, _ in cancelContentsMotion() }
        }
        .environment(model.guideAudio)
        .environment(model.guideAudio?.radio)
        .environment(\.helpVideoWindowVisible, videoWindowVisible)
        .background { HelpVideoWindow(visible: $videoWindowVisible).frame(width: 0, height: 0) }
        .onChange(of: L10n.language, initial: true) { _, _ in
            cancelContentsMotion()
            loadGuide()
        }
        .onAppear { model.guidePack?.read() }
        .onChange(of: model.guidePack?.revision) { _, _ in
            cancelContentsMotion()
            let wasCard = model.guidePack?.installed == nil || navigation.outline.last?.children.isEmpty == true
            loadGuide()
            if wasCard, let chapter = navigation.outline.last { navigation.jump(to: chapter.id) }
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced { cancelContentsMotion() }
        }
        .onChange(of: model.pendingHelpAnchor) { _, reference in
            guard let reference, model.pendingHelpAnchor == reference else { return }
            model.pendingHelpAnchor = nil
            if let target = anchors.resolve(reference) { navigation.jump(to: target.blockID) }
        }
        .onChange(of: navigation.activeHeadingID) { saveReadingPosition() }
        .onChange(of: navigation.manual) { saveReadingPosition() }
        .onChange(of: navigation.automatic) { saveReadingPosition() }
        .onDisappear {
            cancelContentsMotion()
            model.guideReading.flush()
        }
    }

    // 跨章节时直接定位，避免正文和目录同时快速滚过中间内容。
    private func scrollImmediately<ID: Hashable>(_ proxy: ScrollViewProxy, to id: ID, anchor: UnitPoint? = nil) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            proxy.scrollTo(id, anchor: anchor)
        }
    }

    private func returnToVideo(_ url: URL) {
        // 语言切换可能改变块编号，按当前译本重新定位视频及其所属标题。
        guard let block = blocks.first(where: {
            guard case let .video(name) = $0.content else { return false }
            return L10n.resource("Help/\(name)") == url
        }) else { return }
        navigation.jump(to: block.id, headingID: headingIDs[block.id], anchorY: 0.5)
    }

    @State private var isPointerOverContents = false

    private func readingArea(width: CGFloat) -> some View {
        // 两端各保留一种排版；反向播放时也不在中途改变真实正文的宽度。
        let layoutVisible = snapshot.map { contentsRun == nil ? isContentsVisible : !$0.wasVisible }
            ?? isContentsVisible
        let column = HelpContentsMotion.columnWidth(in: width, visible: layoutVisible)
        return document(width: column)
            .overlay {
                if videoWindowVisible, let movie = model.guideAudio?.activeMovie {
                    HelpMovieOverlay(movie: movie) { returnToVideo(movie.url) }
                        .id(movie.url)
                }
            }
            .modifier(HelpReadingSplit(motion: motion, snapshot: snapshot, hasSkin: model.activeSkinID != nil,
                                       outline: contents
                                        .allowsHitTesting(isContentsVisible)
                                        .accessibilityHidden(!isContentsVisible)))
    }

    private var contents: some View {
        HStack(spacing: 0) {
            ScrollViewReader { tocProxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(navigation.outline) { node in
                            HelpOutlineRow(node: node, navigation: navigation,
                                           pack: node.id == navigation.outline.last?.id ? model.guidePack : nil)
                        }
                    }
                    .padding(.vertical, 12)
                    .opacity(isContentsVisible ? 1 : 0)
                }
                .onHover { isPointerOverContents = isContentsVisible && $0 }
                .onChange(of: isContentsVisible ? navigation.activeHeadingID : nil, initial: true) { _, blockID in
                    guard let blockID else {
                        isPointerOverContents = false
                        return
                    }
                    // 正文仍在惯性滚动时，不把手动浏览的目录拉回当前标题。
                    guard !isPointerOverContents || navigation.pendingJump != nil else { return }
                    scrollImmediately(tocProxy, to: blockID)
                }
                .onChange(of: isContentsVisible ? navigation.previewHeadingID : nil) { _, nextID in
                    // 当前行位于目录底端时，只滚动到能露出预告行，不跟随每一档进度。
                    guard let nextID, !isPointerOverContents else { return }
                    scrollImmediately(tocProxy, to: nextID)
                }
            }
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.55))
            .accessibilityLabel(L10n.t("help.toc"))
            Divider()
        }
    }

    private func document(width: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                HelpMarkdownView(
                    blocks: blocks, headingIDs: headingIDs, navigation: navigation,
                    results: results, activeMatch: activeMatch, anchors: anchors,
                    downloadCard: model.guidePack?.showsCard == true ? model.guidePack : nil
                )
                .id(model.guidePack?.revision)
                .environment(\.allowsContentTextSelection, NigateBuildConfig.allowHelpTextSelection)
                // 正文一次按目标宽度排版，目录开合过程中只改变外层视口，不逐帧重排 TextKit 和表格。
                .frame(width: width)
                .frame(minWidth: 0, maxWidth: .infinity)
                .background {
                    HelpDocumentViewport.Marker(viewport: viewport).frame(width: 0, height: 0)
                }
                // 动画只传给淡化层和外框。不能对内层的固定宽度和垂直锚点做插值。
                .transaction { transaction in
                    if contentsRun != nil { transaction.animation = nil }
                }
                .modifier(HelpDocumentFade(motion: motion, wasVisible: snapshot?.wasVisible))
                .environment(\.openURL, OpenURLAction { url in
                    let reference = url.absoluteString
                    guard reference.hasPrefix("#") else { return .systemAction }
                    guard let match = anchors.resolve(reference) else { return .discarded }
                    navigation.jump(to: match.blockID)
                    return .handled
                })
            }
            .onPreferenceChange(HelpReadingPositionKey.self) { position in
                // 恢复、跳转时首帧仍可能是文档顶部，不能用它覆盖目标位置。
                guard navigation.pendingJump == nil, let position, position != readingPosition else { return }
                readingPosition = position
                saveReadingPosition()
            }
            .onPreferenceChange(HelpVisibleBlockKey.self) { candidate in
                guard let candidate, navigation.pendingJump == nil else { return }
                navigation.follow(candidate.headingID, preview: candidate.preview)
            }
            .onChange(of: navigation.pendingJump, initial: true) { _, request in
                guard let request else { return }
                if !request.isReflow { cancelContentsMotion() }
                readingPosition = request.position
                saveReadingPosition()
                let target = HelpScrollTarget.block(request.position.blockID)
                let anchor = UnitPoint(x: 0.5, y: request.position.anchorY)
                scrollImmediately(proxy, to: target, anchor: anchor)
                // 跳到未排版的章节或切换栏宽时，等目标周围的占位替换完再校准锚点。
                DispatchQueue.main.async {
                    guard navigation.pendingJump == request else { return }
                    scrollImmediately(proxy, to: target, anchor: anchor)
                    navigation.finishJump(request)
                    if contentsRun == nil { snapshot = nil }
                }
            }
            .task(id: activeMatch) { @MainActor in
                guard let match = activeMatch, !Task.isCancelled else { return }
                cancelContentsMotion()
                if match.isHeadingAnchor {
                    navigation.jump(to: match.blockID)
                    return
                }
                // 先让懒加载的内容块进入视口，下一轮布局才有具体行和单元格的锚点。
                proxy.scrollTo(HelpScrollTarget.block(match.blockID), anchor: .center)
                guard match.part != .body else { return }
                await Task.yield()
                guard !Task.isCancelled else { return }
                proxy.scrollTo(HelpScrollTarget.fragment(match.blockID, match.part.scrollPart), anchor: .center)
            }
        }
    }
}

private struct HelpToolbarHover: ViewModifier {
    var enabled = true
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background(Color.primary.opacity(enabled && hovering ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 7))
            .onHover { hovering = $0 }
    }
}

private struct HelpReadingToggle: View {
    let history: HelpReadingHistory

    var body: some View {
        let enabled = history.isEnabled
        Toggle(isOn: Binding(get: { history.isEnabled }, set: { history.setEnabled($0, for: L10n.language) })) {
            Image(systemName: enabled ? "bookmark.fill" : "bookmark")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(enabled ? Color.accentColor : .secondary)
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .toggleStyle(.button)
        .buttonStyle(.plain)
        .modifier(HelpToolbarHover())
        .accessibilityLabel(L10n.t("help.rememberReadingPosition"))
    }
}

private struct HelpFindBar: View {
    private let barHeight: CGFloat = 30
    private var field = WindowFieldAppearance()
    let count: Int
    @Binding var selection: Int
    let find: (String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false
    @State private var query = ""
    @FocusState private var focused: Bool

    private var hasQuery: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(spacing: 4) {
            Button(action: focusSearch) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: expanded ? 13 : 16, weight: .medium))
                    .frame(width: barHeight, height: barHeight)
                    .contentShape(Rectangle())
            }
            .modifier(HelpToolbarHover(enabled: !expanded))
            .keyboardShortcut("f", modifiers: .command)
            .accessibilityLabel(L10n.t("help.searchPlaceholder"))

            if expanded {
                TextField(L10n.t("help.searchPlaceholder"), text: $query)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onAppear { focused = true }
                    .onSubmit { move(NSEvent.modifierFlags.contains(.shift) ? -1 : 1) }
                    .onExitCommand(perform: close)
                    .onChange(of: focused) { _, hasFocus in
                        if !hasFocus && !hasQuery { close() }
                    }
                if !query.isEmpty {
                    Button {
                        query = ""
                        focused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .accessibilityLabel(L10n.t("help.clearSearch"))
                }
                if hasQuery {
                    Text(count == 0 ? L10n.t("help.searchNoResult") : L10n.t("help.searchCount", [
                        "current": "\(selection + 1)", "total": "\(count)"
                    ]))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 3)
                }
                if count > 0 {
                    directionButton(previous: true)
                    directionButton(previous: false)
                }
                HStack(spacing: 0) {
                    Divider().frame(height: 16)
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .medium))
                            .frame(width: barHeight, height: barHeight)
                            .contentShape(Rectangle())
                    }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel(L10n.t("help.toggleSearch"))
                }
            }
        }
        .buttonStyle(.plain)
        .frame(width: expanded ? 350 : barHeight, height: barHeight)
        .background {
            if expanded {
                field.background(focused: focused, cornerRadius: 8)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: expanded)
        .onChange(of: query) { _, text in find(text) }
    }

    private func directionButton(previous: Bool) -> some View {
        let label = L10n.t(previous ? "help.searchPrev" : "help.searchNext")
        return Button {
            move(previous ? -1 : 1)
        } label: {
            Image(systemName: previous ? "chevron.up" : "chevron.down")
                .frame(width: 22, height: 26)
        }
        .keyboardShortcut("g", modifiers: previous ? [.command, .shift] : .command)
        .accessibilityLabel(label)
    }

    private func focusSearch() {
        expanded = true
        if focused, let editor = NSApp.keyWindow?.firstResponder as? NSTextView, editor.isFieldEditor {
            editor.selectAll(nil)
        } else {
            focused = true
        }
    }

    private func close() {
        expanded = false
        focused = false
        query = ""
    }

    private func move(_ offset: Int) {
        guard count > 0 else { return }
        selection = (selection + offset + count) % count
    }
}

/// 手动展开的分支一直保留；自动展开只跟随当前标题所在的路径。
@Observable final class HelpOutlineNavigation {
    let outline: [HelpOutlineNode]
    private(set) var activeHeadingID: Int?
    // 正文不订阅预告进度；目录也只有预告行会读取每一档的具体值。
    private(set) var previewHeadingID: Int?
    private(set) var preview: HelpVisibleBlockKey.Preview? {
        didSet {
            if oldValue?.headingID != preview?.headingID { previewHeadingID = preview?.headingID }
        }
    }
    struct Jump: Equatable {
        let id = UUID()
        let position: HelpReadingPosition
        let isReflow: Bool
    }

    private(set) var pendingJump: Jump?
    private(set) var manual: Set<Int> = []
    private(set) var automatic: Set<Int> = []

    func restore(_ position: HelpReadingPosition, selection: Int, manual: Set<Int>, automatic: Set<Int>) {
        activeHeadingID = selection
        self.manual = manual
        self.automatic = automatic
        pendingJump = Jump(position: position, isReflow: true)
    }

    init(outline: [HelpOutlineNode] = []) {
        self.outline = outline
        if let first = outline.first { select(first.id) }
    }

    func isExpanded(_ id: Int) -> Bool {
        manual.contains(id) || automatic.contains(id)
    }

    func toggle(_ id: Int) {
        if isExpanded(id) {
            manual.remove(id)
            automatic.remove(id)
        } else {
            manual.insert(id)
        }
    }

    func jump(to id: Int, headingID: Int? = nil, anchorY: CGFloat = 0) {
        pendingJump = Jump(position: HelpReadingPosition(blockID: id, anchorY: anchorY), isReflow: false)
        select(headingID ?? id)
    }

    func preserveReadingPosition(_ current: HelpReadingPosition?, headingIDs: [Int: Int]) {
        guard let heading = activeHeadingID else { return }
        // 快速反向展开时沿用原目标；读到上一章的过期坐标时退回当前标题。
        let position = pendingJump?.position ?? current
        let target: HelpReadingPosition
        if let position, headingIDs[position.blockID] == heading {
            target = position
        } else {
            target = HelpReadingPosition(blockID: heading)
        }
        pendingJump = Jump(position: target, isReflow: true)
    }

    func finishJump(_ request: Jump) {
        // 连续点击时，旧动画结束不能解除新跳转的保护。
        guard pendingJump == request else { return }
        pendingJump = nil
    }

    func follow(_ id: Int, preview: HelpVisibleBlockKey.Preview? = nil) {
        guard pendingJump == nil else { return }
        if activeHeadingID != id { select(id) }
        self.preview = preview?.headingID == id ? nil : preview
    }

    private func select(_ id: Int) {
        activeHeadingID = id
        preview = nil
        automatic.removeAll()
        // 标题 ID 按正文顺序递增，每层只进入包含目标的那个分支。
        var siblings = outline
        while let node = siblings.last(where: { $0.id <= id }), !node.children.isEmpty {
            automatic.insert(node.id)
            if node.id == id { break }
            siblings = node.children
        }
    }
}

struct HelpOutlineRow: View {
    let node: HelpOutlineNode
    var depth: Int = 0
    let navigation: HelpOutlineNavigation
    var pack: HelpContentPack? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isExpanded: Bool { navigation.isExpanded(node.id) }
    private var isActive: Bool { node.id == navigation.activeHeadingID }
    private var previewProgress: CGFloat? {
        guard navigation.previewHeadingID == node.id else { return nil }
        return navigation.preview?.progress
    }

    @Environment(\.colorScheme) private var colorScheme

    // 展开分支和目录定位可能在同一帧发生，只动画化颜色、透明度和箭头角度，不插值行的位置。
    private var selectionMotion: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.2) }
    private var previewMotion: Animation? { reduceMotion ? nil : .easeOut(duration: 0.1) }

    private var rowTitle: some View {
        let title = Text(node.heading.outlineTitle ?? node.heading.title)
        let dark = colorScheme == .dark
        let progress = previewProgress ?? 0
        let opacity = depth == 0 ? 1.0 : 0.8 + (dark ? 0.2 * progress : 0)
        // 应用与系统外观可能不同。保留 SwiftUI 的动态正文色，夜间只叠加少量强调色。
        return title
            .animation(selectionMotion) { content in
                content.foregroundStyle(isActive ? Color.accentColor : Color.primary.opacity(opacity))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                title.foregroundStyle(Color.accentColor)
                    .animation(previewMotion) { content in
                        content.opacity(progress * (dark ? 0.32 : 0.85))
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .font(.system(size: 13, weight: depth == 0 || isActive ? .medium : .regular))
            .multilineTextAlignment(.leading)
            .lineLimit(2)
            .accessibilityLabel(node.heading.title)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 2) {
                if node.children.isEmpty {
                    Color.clear
                        .frame(width: 16, height: 18)
                } else {
                    Button {
                        navigation.toggle(node.id)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.secondary)
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { content in
                                content.rotationEffect(.degrees(isExpanded ? 90 : 0))
                            }
                            .frame(width: 16, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isExpanded ? L10n.t("help.tocCollapse") : L10n.t("help.tocExpand"))
                }

                Button {
                    navigation.jump(to: node.id)
                } label: {
                    rowTitle
                        .padding(.vertical, 6)
                        .padding(.horizontal, 5)
                        .frame(minHeight: 31)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isActive ? .isSelected : [])

                if let pack {
                    if !pack.showsCard {
                        HelpContentPackMenu(pack: pack)
                    } else {
                        Button { navigation.jump(to: node.id) } label: {
                            Group {
                                switch pack.phase {
                                case .downloading(let bytes, let total, _):
                                    Text(verbatim: "\(bytes * 100 / total)%").font(.caption.monospacedDigit())
                                case .preparing, .verifying, .installing:
                                    ProgressView().controlSize(.mini)
                                case .ready: Image(systemName: "checkmark.circle")
                                case .failed: Image(systemName: "exclamationmark.triangle")
                                default: Image(systemName: "icloud.and.arrow.down")
                                }
                            }.frame(minWidth: 22, minHeight: 24).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.t(pack.phase == .ready ? "dlc.read" : "dlc.download"))
                    }
                }
            }
            .padding(.leading, CGFloat(depth) * 12 + 5)
            .padding(.trailing, 4)
            .background {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.accentColor)
                    .animation(selectionMotion) { content in
                        content.opacity(isActive ? 0.14 : 0)
                    }
            }
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(Color.accentColor)
                    .frame(width: 2)
                    .padding(.vertical, 6)
                    .padding(.leading, 2)
                    .animation(previewMotion) { content in
                        content.opacity(previewProgress.map { 0.3 + 0.5 * $0 } ?? 0)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 8)
            .id(node.heading.blockID)

            if isExpanded {
                ForEach(node.children) { child in
                    HelpOutlineRow(node: child, depth: depth + 1, navigation: navigation)
                }
            }
        }
    }
}
