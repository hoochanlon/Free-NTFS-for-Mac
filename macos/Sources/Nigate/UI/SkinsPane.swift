import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

struct SkinArtwork {
    let id: String
    let image: CGImage
    let movie: AVURLAsset?

    static func loadMovie(for id: String, from store: SkinImageStore) async -> AVURLAsset? {
        guard SkinImageStore.isVideo(id), let url = await store.videoURL(for: id) else { return nil }
        return await LoopingVideoBackground.loadAsset(at: url)
    }
}

extension EnvironmentValues {
    @Entry var activeSkin: SkinArtwork? = nil
}

/// 主窗口和弹窗共享图片或视频封面；托盘可在主窗口关闭时独立显示。
struct SkinImageProvider: ViewModifier {
    @EnvironmentObject private var model: AppModel
    @State private var loaded: SkinArtwork?
    var isTray = false
    var clearsInvalidSelection = true
    var store: SkinImageStore = .shared

    func body(content: Content) -> some View {
        let selection = model.activeSkinID
        let revision = model.skinRevision
        content
            // 换图期间保留上一张，恢复默认背景则立即清空。
            .environment(\.activeSkin, selection == nil ? nil : loaded)
            .task(id: revision) {
                guard !Task.isCancelled, model.skinRevision == revision else { return }
                guard let selection else {
                    loaded = nil
                    return
                }
                // 快速切回已经显示的皮肤时，无须再次解码或重启播放器。
                if let loaded, loaded.id == selection,
                   loaded.movie != nil || !SkinImageStore.isVideo(selection) { return }
                let image = await store.image(for: selection, maxPixelSize: isTray ? 1440 : 2880)
                guard !Task.isCancelled, model.skinRevision == revision else { return }
                guard let image else {
                    loaded = nil
                    // 只有正式主窗口负责清理失效的背景设置，托盘和独立预览只回退到纯色。
                    if !isTray && clearsInvalidSelection {
                        model.settings.skinID = nil
                        model.persist()
                        model.toast = AppToast(text: L10n.t("skin.loadFailed"), isError: true)
                    }
                    return
                }
                loaded = SkinArtwork(id: selection, image: image, movie: nil)
                guard let asset = await SkinArtwork.loadMovie(for: selection, from: store),
                      !Task.isCancelled, model.skinRevision == revision else { return }
                loaded = SkinArtwork(id: selection, image: image, movie: asset)
            }
    }
}

struct SkinBackground: View {
    enum Surface { case window, tray, dialog }
    var surface: Surface = .window

    var body: some View {
        switch surface {
        case .window:
            Color(nsColor: .windowBackgroundColor)
                .overlay { Artwork() }
                .allowsHitTesting(false)
        case .dialog:
            Artwork(still: true)
        case .tray:
            Artwork().modifier(SkinImageProvider(isTray: true))
        }
    }

    private struct Artwork: View {
        @Environment(\.activeSkin) private var skin
        @Environment(\.colorScheme) private var scheme
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        var still = false

        var body: some View {
            Color.clear
                .overlay {
                    if let skin {
                        if !still, !reduceMotion, let movie = skin.movie {
                            LoopingVideoBackground(asset: movie, poster: skin.image).id(movie.url)
                        } else {
                            Image(decorative: skin.image, scale: 1).resizable().scaledToFill()
                        }
                    }
                }
                .opacity(scheme == .dark ? 0.34 : 0.23)
                .clipped()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// 壁纸、预览与手册共用的静音背景。视图可额外按滚动位置控制播放。
struct LoopingVideoBackground: NSViewRepresentable {
    let asset: AVURLAsset
    var poster: CGImage? = nil
    var shouldPlay = true

    static func loadAsset(at url: URL) async -> AVURLAsset? {
        guard url.isFileURL, !Task.isCancelled else { return nil }
        // 构造 AVPlayerLooper 前确认时长有效，否则保留封面或底色。
        let asset = AVURLAsset(url: url, options: [
            AVURLAssetReferenceRestrictionsKey: AVAssetReferenceRestrictions.forbidAll.rawValue
        ])
        guard let (duration, playable) = try? await asset.load(.duration, .isPlayable),
              playable, duration.seconds.isFinite, duration.seconds > 0, !Task.isCancelled else { return nil }
        return asset
    }

    func makeNSView(context: Context) -> PlayerView {
        PlayerView(asset: asset, poster: poster, shouldPlay: shouldPlay)
    }

    func updateNSView(_ view: PlayerView, context: Context) {
        view.shouldPlay = shouldPlay
    }

    static func dismantleNSView(_ view: PlayerView, coordinator: ()) {
        view.stop()
    }

    final class PlayerView: NSView {
        private let asset: AVURLAsset
        private let player = AVQueuePlayer()
        private var looper: AVPlayerLooper?
        var shouldPlay: Bool {
            didSet {
                if shouldPlay != oldValue { updatePlayback() }
            }
        }

        init(asset: AVURLAsset, poster: CGImage?, shouldPlay: Bool) {
            self.asset = asset
            self.shouldPlay = shouldPlay
            super.init(frame: .zero)
            player.isMuted = true
            player.preventsDisplaySleepDuringVideoPlayback = false
            player.allowsExternalPlayback = false

            let backdrop = CALayer()
            backdrop.contents = poster
            backdrop.contentsGravity = .resizeAspectFill
            backdrop.masksToBounds = true
            let video = AVPlayerLayer(player: player)
            video.videoGravity = .resizeAspectFill
            video.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            backdrop.addSublayer(video)
            layer = backdrop
            wantsLayer = true
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let center = NotificationCenter.default
            let change = NSWindow.didChangeOcclusionStateNotification
            center.removeObserver(self, name: change, object: nil)
            if let window {
                center.addObserver(self, selector: #selector(updatePlayback(_:)), name: change, object: window)
            }
            updatePlayback()
        }

        override func viewDidHide() {
            super.viewDidHide()
            player.pause()
        }

        override func viewDidUnhide() {
            super.viewDidUnhide()
            updatePlayback()
        }

        @objc private func updatePlayback(_ notification: Notification? = nil) {
            guard shouldPlay, window?.occlusionState.contains(.visible) == true, !isHiddenOrHasHiddenAncestor else {
                player.pause()
                return
            }
            if looper == nil {
                looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(asset: asset))
            }
            player.play()
        }

        func stop() {
            NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
            player.pause()
            looper?.disableLooping()
            player.removeAllItems()
        }
    }
}

/// 只绘制主窗口卡片的衬底，让各卡片透出同一张窗口底图。
struct WindowCardBackground: View {
    @EnvironmentObject private var model: AppModel
    static let skinFill = Color(nsColor: .controlBackgroundColor).opacity(0.22)

    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(model.activeSkinID == nil ? Color(nsColor: .controlBackgroundColor) : Self.skinFill)
    }
}

/// 仅用于操作按钮或只含操作按钮的行，不覆盖折叠开关、图片预览及弹窗。
struct WindowActionChrome: ViewModifier {
    @EnvironmentObject private var model: AppModel
    var nativeBordered = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if model.activeSkinID != nil {
            content.buttonStyle(WindowSkinButtonStyle())
        } else if nativeBordered {
            content.buttonStyle(.bordered)
        } else {
            content
        }
    }
}

/// 只共享皮肤的填色和描边，主窗口与托盘各自决定按钮尺寸。
struct WindowSkinButtonBackground: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var scheme
    let pressed: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let base = scheme == .dark ? Color.black : Color.white
        let fill = pressed ? Color.accentColor.opacity(0.24) : base.opacity(isEnabled ? 0.28 : 0.10)
        let edge = Color.primary.opacity(isEnabled ? (pressed ? 0.30 : 0.17) : 0.08)
        shape.fill(fill)
            .overlay(shape.strokeBorder(edge, lineWidth: 1).allowsHitTesting(false))
    }
}

private struct WindowSkinButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize
    @Environment(\.font) private var inheritedFont

    func makeBody(configuration: Configuration) -> some View {
        let isLarge = controlSize == .large
        configuration.label
            .font(isLarge ? .system(size: 14) : inheritedFont)
            .foregroundStyle(isEnabled ? Color.primary : Color.secondary)
            .padding(.horizontal, isLarge ? 12 : 8)
            .padding(.vertical, isLarge ? 5 : 3)
            .frame(minHeight: isLarge ? 30 : 22)
            .contentShape(Rectangle())
            .background { WindowSkinButtonBackground(pressed: isEnabled && configuration.isPressed) }
    }
}

struct SkinsPane: View {
    @EnvironmentObject private var model: AppModel
    @State private var custom: [String] = []
    @State private var previewID: String?
    @State private var picking = false
    // nil 是普通浏览模式，空集合表示已经进入多选但尚未勾选。
    @State private var selection: Set<String>?
    @State private var pendingRemoval: Removal?
    @State private var busy = false
    @StateObject private var drag = SkinDragSession()
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 16), count: 3)
    private let store: SkinImageStore

    private struct Removal: Identifiable {
        let ids: Set<String>
        var id: Set<String> { ids }
    }

    init(store: SkinImageStore = .shared) {
        self.store = store
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(L10n.t("skin.title")).font(.title2.bold())
                    Spacer()
                    Button {
                        select(nil)
                    } label: {
                        Label(L10n.t("skin.restore"), systemImage: "arrow.counterclockwise")
                    }
                    .modifier(WindowActionChrome())
                    .controlSize(.large)
                    .disabled(model.settings.skinID == nil || selection != nil)
                }
                Text(L10n.t("skin.builtIn")).font(.headline)
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(SkinImageStore.builtIns, id: \.self) { id in
                        tile(id)
                    }
                }
                .disabled(selection != nil)
                customHeader
                    .modifier(WindowActionChrome())
                    .controlSize(.large)
                    .padding(.top, 6)
                LazyVGrid(columns: columns, spacing: 16) {
                    if selection == nil { addButton }
                    ForEach(custom, id: \.self) { id in
                        customTile(id)
                    }
                }
            }
            .padding(24)
            .disabled(busy)
        }
        .dialogBackgroundLocked(pendingRemoval != nil || picking)
        .task {
            do {
                let ids = try await store.customIDs()
                guard !Task.isCancelled else { return }
                custom = model.settings.orderedCustomSkinIDs(ids)
                selection?.formIntersection(custom)
                if custom.isEmpty { selection = nil }
            } catch { model.toast = AppToast(text: L10n.t("skin.loadFailed"), isError: true) }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: Self.backgroundTypes) { result in
            Task { await add(result) }
        }
        .sheet(item: $pendingRemoval) { request in
            removalConfirmation(request.ids)
        }
    }

    private var customHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(L10n.t("skin.custom")).font(.headline)
                Text("\(custom.count)/\(SkinImageStore.maxCustomSkins)")
                    .monospacedDigit().foregroundStyle(.secondary)
                Spacer()
                if selection != nil {
                    Button(L10n.t("dialog.cancel")) { selection = nil }
                } else if !custom.isEmpty {
                    Button(L10n.t("skin.selectMultiple")) { selection = [] }
                }
            }
            if let selected = selection {
                HStack {
                    let allSelected = selected.count == custom.count
                    Button(L10n.t(allSelected ? "skin.deselectAll" : "skin.selectAll")) {
                        selection = allSelected ? [] : Set(custom)
                    }
                    Spacer()
                    Button(removeSelectedLabel(selected.count), role: .destructive) {
                        pendingRemoval = Removal(ids: selected)
                    }
                    .disabled(selected.isEmpty)
                }
            } else {
                Text(importHint).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if customLimitReached {
                    Text(customLimitNotice).font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func removeSelectedLabel(_ count: Int) -> String {
        L10n.t("skin.removeSelected", ["count": String(count)])
    }

    @ViewBuilder
    private func customTile(_ id: String) -> some View {
        if let selected = selection {
            // 多选时移除会接管鼠标事件的拖放层，整张卡片都用于勾选。
            tile(id)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: selected.contains(id) ? "checkmark.circle.fill" : "circle")
                        .font(.title2).foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(.black.opacity(0.58), in: Circle())
                        .padding(8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
        } else {
            tile(id)
                .opacity(drag.source == id ? 0.5 : 1)
                .overlay {
                    if drag.target == id {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.accentColor.opacity(0.22))
                            .strokeBorder(.white, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                            .allowsHitTesting(false)
                    }
                }
                .overlay {
                    SkinDragArea(id: id, session: drag, select: { select(id) }, move: move)
                        .accessibilityHidden(true)
                }
                // 与删除按钮一样，预览按钮要在拖动层上方，避免点击时应用壁纸。
                .overlay(alignment: .bottomLeading) {
                    if SkinImageStore.isVideo(id) {
                        previewButton(id)
                    }
                }
                .overlay(alignment: .topTrailing) { removeButton(id) }
        }
    }

    private func previewButton(_ id: String) -> some View {
        let playing = previewID == id
        return Button {
            previewID = playing ? nil : id
        } label: {
            Image(systemName: playing ? "stop.circle.fill" : "play.circle.fill")
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(6)
        .onDisappear {
            if previewID == id { previewID = nil }
        }
    }

    private var importHint: String {
        L10n.t("skin.importHint", [
            "imageMB": String(SkinImageStore.maxImageMB),
            "videoMB": String(SkinImageStore.maxVideoMB),
            "count": String(SkinImageStore.maxCustomSkins)
        ])
    }

    private var customLimitReached: Bool { custom.count >= SkinImageStore.maxCustomSkins }

    private var customLimitNotice: String {
        L10n.t("skin.customLimitReached", ["count": String(SkinImageStore.maxCustomSkins)])
    }

    private var addButton: some View {
        let color = customLimitReached ? Color.secondary : Color.accentColor
        return Button { picking = true } label: {
            RoundedRectangle(cornerRadius: 12)
                .fill(.thinMaterial)
                .strokeBorder(color.opacity(0.65), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay {
                    VStack(spacing: 8) {
                        Image(systemName: "plus.circle").font(.largeTitle)
                        Text(L10n.t("skin.add")).font(.headline)
                            .multilineTextAlignment(.center)
                    }
                    .padding(8)
                    .foregroundStyle(color)
                }
        }
        .buttonStyle(.plain)
        .disabled(customLimitReached)
    }

    private static let backgroundTypes: [UTType] = [.image, .mpeg4Movie, .quickTimeMovie]
        + [UTType(filenameExtension: "m4v")].compactMap { $0 }

    // 确认期间使用打开弹窗时的快照，不根据后续的选择变化扩大删除范围。
    private func removalConfirmation(_ ids: Set<String>) -> some View {
        let title = selection == nil ? L10n.t("skin.remove") : removeSelectedLabel(ids.count)
        let message = ids.count > 1
            ? L10n.t("skin.confirmSelected", ["count": String(ids.count)])
            : L10n.t("skin.confirm")
        return VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            Text(message)
                .fixedSize(horizontal: false, vertical: true)
            SheetConfirmationButtons(spacing: 8) {
                Button(L10n.t("dialog.cancel"), role: .cancel) { pendingRemoval = nil }
                    .keyboardShortcut(.cancelAction)
                Button(title, role: .destructive) {
                    pendingRemoval = nil
                    Task { await remove(ids) }
                }
            }
            .buttonStyle(RemovalButtonStyle())
        }
        .padding(20)
        .frame(width: 360)
        .background { SkinBackground(surface: .dialog).ignoresSafeArea() }
    }

    private struct RemovalButtonStyle: ButtonStyle {
        @Environment(\.controlSize) private var controlSize
        @Environment(\.font) private var inheritedFont

        func makeBody(configuration: Configuration) -> some View {
            let isLarge = controlSize == .large
            let destructive = configuration.role == .destructive
            let color: Color = destructive ? .red : .primary
            let opacity = destructive ? 0.16 : 0.08
            return configuration.label
                .font(isLarge ? .system(size: 14) : inheritedFont)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(color)
                .padding(.horizontal, isLarge ? 16 : 14)
                .padding(.vertical, isLarge ? 5 : 0)
                .frame(minWidth: 64, minHeight: isLarge ? 30 : 24)
                .background(color.opacity(configuration.isPressed ? opacity + 0.10 : opacity), in: Capsule())
                .contentShape(Capsule())
        }
    }

    private func tile(_ id: String) -> some View {
        let selected = selection?.contains(id) ?? (model.settings.skinID == id)
        let artworkID = model.skinArtworkID(for: id)
        let name = SkinImageStore.builtIns.contains(id) ? artworkID : nil
        let isVideo = SkinImageStore.isVideo(artworkID)
        return Button {
            if selection == nil {
                select(id)
            } else if name == nil {
                selection?.formSymmetricDifference([id])
            }
        } label: {
            SkinPreview(id: artworkID, store: store, previewID: $previewID)
                .overlay(alignment: .bottom) {
                    HStack {
                        if isVideo, name != nil || selection != nil {
                            Image(systemName: "play.circle.fill").font(.title2)
                        }
                        if let name {
                            Text(verbatim: name).font(.headline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        Spacer(minLength: 0)
                        if selected, selection == nil {
                            Image(systemName: "checkmark.circle.fill").font(.title2).fixedSize()
                        }
                    }
                    .frame(minHeight: isVideo ? 20 : 0)
                    .padding(12)
                    .foregroundStyle(.white)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.72)], startPoint: .top, endPoint: .bottom))
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: 12).strokeBorder(Color.accentColor, lineWidth: 3)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name ?? L10n.t("skin.custom"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func removeButton(_ id: String) -> some View {
        Button { pendingRemoval = Removal(ids: [id]) } label: {
            Image(systemName: "trash")
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(.black.opacity(0.58), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.t("skin.remove"))
        .padding(8)
    }

    // 只接受窗口在松开位置实际命中的另一张自定义壁纸。
    @MainActor
    private final class SkinDragSession: ObservableObject {
        @Published var source: String?
        @Published var target: String?

        func destination(from view: SkinDragArea.MouseView, at point: NSPoint) -> String? {
            guard let content = view.window?.contentView,
                  let parent = content.superview,
                  let other = content.hitTest(parent.convert(point, from: nil)) as? SkinDragArea.MouseView,
                  other.session === self, other.enabled, other.id != view.id else { return nil }
            return other.id
        }

        func clear() {
            source = nil
            target = nil
        }
    }

    // 点击与拖动共用按下时的视图，不让选图按钮和系统拖放争抢鼠标事件。
    private struct SkinDragArea: NSViewRepresentable {
        let id: String
        let session: SkinDragSession
        let select: () -> Void
        let move: (String, String) -> Void

        func makeNSView(context: Context) -> MouseView { MouseView() }

        func updateNSView(_ view: MouseView, context: Context) {
            view.identifier = NSUserInterfaceItemIdentifier("skin-tile:\(id)")
            view.id = id
            view.session = session
            view.enabled = context.environment.isEnabled
            view.select = select
            view.move = move
        }

        final class MouseView: NSView {
            var id = ""
            weak var session: SkinDragSession?
            var enabled = true
            var select: (() -> Void)?
            var move: ((String, String) -> Void)?
            private var start: NSPoint?

            override var mouseDownCanMoveWindow: Bool { false }
            override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

            override func resetCursorRects() {
                addCursorRect(visibleRect, cursor: .openHand)
            }

            override func mouseDown(with event: NSEvent) {
                guard enabled else { return }
                start = event.locationInWindow
            }

            override func mouseDragged(with event: NSEvent) {
                guard let start, let session, enabled else { return }
                let point = event.locationInWindow
                if session.source != id {
                    guard hypot(point.x - start.x, point.y - start.y) >= 4 else { return }
                    session.source = id
                    NSCursor.closedHand.set()
                }
                autoscroll(with: event)
                let target = session.destination(from: self, at: point)
                if session.target != target { session.target = target }
            }

            override func mouseUp(with event: NSEvent) {
                guard start != nil, let session else { return }
                start = nil
                let point = event.locationInWindow
                if session.source == id {
                    let target = session.destination(from: self, at: point)
                    session.clear()
                    window?.invalidateCursorRects(for: self)
                    if enabled, let target { move?(id, target) }
                } else if enabled, visibleRect.contains(convert(point, from: nil)) {
                    select?()
                }
            }

            override func viewWillMove(toWindow newWindow: NSWindow?) {
                if newWindow == nil {
                    start = nil
                    if session?.source == id { session?.clear() }
                }
                super.viewWillMove(toWindow: newWindow)
            }
        }
    }

    private func move(_ id: String, to target: String) {
        guard !busy, id != target, let from = custom.firstIndex(of: id),
              let to = custom.firstIndex(of: target) else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            custom.remove(at: from)
            custom.insert(id, at: to)
        }
        saveCustomOrder()
    }

    private func saveCustomOrder() {
        model.settings.customSkinOrder = custom.isEmpty ? nil : custom
        model.persist()
    }

    private func select(_ id: String?) {
        guard model.settings.skinID != id else {
            if id != nil { model.retrySkinLoad() }
            return
        }
        model.settings.skinID = id
        model.persist()
    }

    private func add(_ result: Result<URL, Error>) async {
        busy = true
        defer { busy = false }
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let id = try await store.importBackground(from: url)
            custom.insert(id, at: 0)
            model.settings.skinID = id
            saveCustomOrder()
        } catch let error as SkinImageStore.ImportError {
            let message: String
            switch error {
            case .imageTooLarge:
                message = L10n.t("skin.imageTooLarge", ["imageMB": String(SkinImageStore.maxImageMB)])
            case .videoTooLarge:
                message = L10n.t("skin.videoTooLarge", ["videoMB": String(SkinImageStore.maxVideoMB)])
            case .duplicateImage:
                message = L10n.t("skin.duplicateImage")
            case .customLimitReached:
                message = customLimitNotice
                if let ids = try? await store.customIDs() { custom = model.settings.orderedCustomSkinIDs(ids) }
            }
            model.toast = AppToast(text: message, isError: true)
        } catch {
            model.toast = AppToast(text: L10n.t("skin.importFailed"), isError: true)
        }
    }

    private func remove(_ ids: Set<String>) async {
        guard !busy, !ids.isEmpty else { return }
        busy = true
        defer { busy = false }
        let removed = await store.removeBackgrounds(ids)
        if !removed.isEmpty {
            custom.removeAll { removed.contains($0) }
            if let active = model.settings.skinID, removed.contains(active) {
                model.settings.skinID = nil
            }
            saveCustomOrder()
        }
        if removed == ids {
            selection = nil
        } else if selection != nil {
            selection = ids.subtracting(removed)
            model.toast = AppToast(text: L10n.t("skin.removeSomeFailed"), isError: true)
        } else {
            model.toast = AppToast(text: L10n.t("skin.removeFailed"), isError: true)
        }
    }
}

struct SkinPreview: View {
    let id: String
    let store: SkinImageStore
    @Binding var previewID: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var loadedImage: CGImage?
    @State private var movie: AVURLAsset?

    private var image: CGImage? {
        SkinImageStore.builtInPreviews[id] ?? loadedImage
    }

    private var shouldPlay: Bool {
        // 减弱动态效果只限制自动播放，仍允许用户主动预览自定义视频。
        if previewID == id { return true }
        return !reduceMotion && SkinImageStore.builtIns.contains(id) && SkinImageStore.isVideo(id)
    }

    var body: some View {
        Color.secondary.opacity(0.12)
            .aspectRatio(16 / 9, contentMode: .fit)
            .overlay {
                if let image, shouldPlay, let movie {
                    LoopingVideoBackground(asset: movie, poster: image)
                        .id(movie.url)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                } else if let image {
                    Image(decorative: image, scale: 1).resizable().scaledToFill()
                } else {
                    Image(systemName: "photo")
                }
            }
            // 填满卡片时，超出边界的长图不能抢走相邻卡片的点击。
            .contentShape(Rectangle())
            .task(id: shouldPlay) {
                movie = nil
                // 仅自定义背景或缺少随包封面时才从原始媒体生成预览。
                if image == nil {
                    let preview = await store.image(for: id, maxPixelSize: 560, isPreview: true)
                    guard !Task.isCancelled else { return }
                    loadedImage = preview
                }
                guard shouldPlay else { return }
                let asset = image == nil ? nil : await SkinArtwork.loadMovie(for: id, from: store)
                guard !Task.isCancelled else { return }
                movie = asset
                if asset == nil, previewID == id { previewID = nil }
            }
    }
}
