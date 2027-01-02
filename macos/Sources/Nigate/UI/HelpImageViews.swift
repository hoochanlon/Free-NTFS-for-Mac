import SwiftUI
import AppKit
import ImageIO

/// 只预备阅读提示的标识；若紧随其后的是单张截图则一并预备，不跨过电台等内容预载后续媒体。
@MainActor
final class HelpIntroImages {
    private(set) var images: [String: NSImage] = [:]

    static func names(in blocks: [HelpBlock]) -> [String] {
        for (index, block) in blocks.enumerated() {
            guard case let .advisory(card) = block.content else { continue }
            var names = card.badges.map(\.name)
            for next in blocks.dropFirst(index + 1) {
                switch next.content {
                case .heading(3, _), .paragraph: continue
                case let .image(name, _) where name.hasSuffix(".jpg"): names.append(name)
                default: break
                }
                break
            }
            return names
        }
        return []
    }

    func prepare(_ names: [String]) async {
        let missing = names.filter { images[$0] == nil }
        guard !missing.isEmpty, !Task.isCancelled else { return }
        let decoded = await Self.decode(missing)
        guard !Task.isCancelled else { return }
        images.merge(decoded) { existing, _ in existing }
    }

    // 独立创建并移交给主线程。未准备好时视图仍可直接按原路径加载，不等待任务。
    nonisolated static func decode(_ names: [String], maxPixels: Int = Int(HelpImageLayout.width * 2)) async -> sending [String: NSImage] {
        var images: [String: NSImage] = [:]
        for name in names {
            if Task.isCancelled { break }
            guard let url = HelpImageLayout.url(for: name) else { continue }
            if url.pathExtension == "svg" {
                // NSImage 会把 SVG 栅格化推迟到首次绘制；在这里取出位图，保留原始宽高比。
                guard let badge = NSImage(contentsOf: url),
                      let bitmap = badge.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
                images[name] = NSImage(cgImage: bitmap, size: badge.size)
            } else if let source = CGImageSourceCreateWithURL(url as CFURL, nil) {
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixels,
                    kCGImageSourceShouldCacheImmediately: true
                ]
                if let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                    images[name] = NSImage(cgImage: image, size: .zero)
                }
            }
        }
        return images
    }
}

extension EnvironmentValues {
    @Entry var helpIntroImages: HelpIntroImages? = nil
}

/// 正文媒体的圆角与内描边共用同一条轮廓，图组只在最外层应用一次。
struct HelpInlineMediaStyle: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.pixelLength) private var pixelLength

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        let dark = colorScheme == .dark
        let color: Color = dark ? .white : .black
        let opacity = contrast == .increased ? 0.22 : (dark ? 0.14 : 0.12)
        content
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(color.opacity(opacity), lineWidth: pixelLength)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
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

/// 底图始终不透明，后续图片按顺序叠加，画幅由底图决定。
struct HelpCrossfadeOverlay: View {
    let images: [NSImage]
    var contentMode: ContentMode = .fit
    var onFrameChange: ((Int) -> Void)?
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
                            .aspectRatio(contentMode: contentMode)
                    }
                    .clipped()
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
        .task(id: visibleCount) {
            guard let onFrameChange else { return }
            // 过渡到一半时，新画面开始占主导，点击预览也随之切换。
            do {
                try await Task.sleep(for: .seconds(fade / 2))
                onFrameChange(visibleCount)
            } catch { return }
        }
        .onDisappear {
            visibleCount = 0
            onFrameChange?(0)
        }
    }
}

struct HelpImageCarousel: View {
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
        VStack(spacing: 8) {
            if flashback {
                let urls = slides.map { HelpImageLayout.url(for: $0.name) }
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
                let images = HelpImageLayout.previewImages(slides)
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
                            .modifier(HelpInlineMediaStyle())
                            .contentShape(Rectangle())
                            .onTapGesture { preview.present(item, in: images) }
                            .allowsHitTesting(item.id == selection)
                            .opacity(item.id == selection ? 1 : 0)
                            .accessibilityHidden(true)
                    }
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: selection)
            }

            if slides.indices.contains(selection), !slides[selection].alt.isEmpty {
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
            .accessibilityLabel(Text(verbatim: slides[index].alt.isEmpty ? "\(index + 1) / \(slides.count)" : slides[index].alt))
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

/// 每张图只注册一个 AppKit 光标区域，窗口重新获得焦点时由系统自动恢复。
private struct HelpThumbnailCursor: NSViewRepresentable {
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

struct HelpImageThumbnail<Content: View>: View {
    let image: Content
    let alt: String
    let crossfadeFrames: [HelpPreviewImage]
    let preview: (HelpPreviewImage?) -> Void
    @Environment(\.isDialogBackgroundLocked) private var locked
    @State private var hovering = false
    @State private var previewFrame = 0

    var body: some View {
        let zoomLabel = Text(verbatim: L10n.t("help.zoomImage"))
        Button {
            let index = previewFrame - 1 // 第 0 帧是底图。
            preview(crossfadeFrames.indices.contains(index) ? crossfadeFrames[index] : nil)
        } label: {
            image
                .overlay {
                    if !crossfadeFrames.isEmpty {
                        HelpCrossfadeOverlay(images: crossfadeFrames.map(\.image), contentMode: .fill) {
                            previewFrame = $0
                        }
                    }
                }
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
                HelpThumbnailCursor().allowsHitTesting(false)
            }
        }
        .accessibilityLabel(zoomLabel)
        .accessibilityValue(Text(verbatim: alt))
    }
}

struct HelpAnimatedImage: NSViewRepresentable {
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
