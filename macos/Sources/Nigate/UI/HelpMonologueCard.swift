import AppKit
import AVFoundation
import AVKit
import SwiftUI

struct HelpMonologueCard: View {
    let monologue: HelpMonologue
    let blockID: Int
    let font: NSFont
    let originalHighlights: HelpTextHighlights
    let attributionHighlights: HelpTextHighlights

    @State private var showsTranslation = false
    @State private var player: AVPlayer?

    private let mist = Color(red: 0.66, green: 0.86, blue: 0.95)

    private var quoteFont: NSFont {
        let descriptor = font.fontDescriptor.withDesign(.serif) ?? font.fontDescriptor
        return NSFont(descriptor: descriptor, size: font.pointSize + 2) ?? font
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "quote.opening").font(.title2)
                    Rectangle().fill(mist.opacity(0.25)).frame(height: 1)
                    Image(systemName: "cloud.rain.fill")
                }
                .foregroundStyle(mist)
                .accessibilityHidden(true)

                HelpMarkdownText(
                    source: monologue.original, font: quoteFont, color: .white,
                    lineSpacing: 6, alignment: .natural, highlights: originalHighlights, isLiteral: true
                )
                HelpMarkdownText(
                    source: monologue.attribution, font: font, color: NSColor(mist),
                    alignment: .right, highlights: attributionHighlights, isLiteral: true
                )
                .id(HelpScrollTarget.fragment(blockID, .item(0)))

                if let translation = monologue.translation {
                    translationControl(translation)
                }
            }
            .padding(20)

            if let url = L10n.resource("Help/videos/\(monologue.videoName)") {
                movie(url)
            }
        }
        .frame(maxWidth: HelpImageLayout.width)
        .background(LinearGradient(
            colors: [Color(red: 0.10, green: 0.20, blue: 0.27), Color(red: 0.025, green: 0.045, blue: 0.08)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        ))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(mist.opacity(0.25))
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
    }

    private func translationControl(_ translation: HelpMonologue.Translation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                showsTranslation.toggle()
            } label: {
                HStack {
                    Image(systemName: "character.bubble")
                    Text(translation.label)
                    Spacer()
                    Image(systemName: showsTranslation ? "chevron.up" : "chevron.down")
                }
                .font(.callout.weight(.medium))
                .foregroundStyle(mist)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(mist.opacity(0.11), in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(translation.label))

            if showsTranslation {
                HelpMarkdownText(
                    source: translation.text, font: font, color: NSColor(white: 0.94, alpha: 1),
                    lineSpacing: 5, alignment: .natural, isLiteral: true
                )
            }
        }
    }

    private func movie(_ url: URL) -> some View {
        // 按片源比例预留画面，展开译文时保留播放器和播放进度。
        Color.black
            .aspectRatio(504.0 / 198.0, contentMode: .fit)
            .overlay {
                if let player {
                    HelpMoviePlayer(player: player)
                }
            }
            .onAppear {
                let asset = AVURLAsset(url: url, options: [
                    AVURLAssetReferenceRestrictionsKey: AVAssetReferenceRestrictions.forbidAll.rawValue
                ])
                player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
            }
            .onDisappear {
                player?.pause()
                player = nil
            }
    }
}

// 直接引用 AVPlayerView，让可执行文件链接 AVKit，避免 SwiftUI VideoPlayer 加载时找不到父类。
private final class HelpMoviePlayerView: AVPlayerView {
    private var scrollMonitor: Any?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        removeScrollMonitor()

        guard window != nil else { return }
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self,
                  let playerWindow = self.window,
                  event.window === playerWindow,
                  event.scrollingDeltaY != 0,
                  self.bounds.contains(self.convert(event.locationInWindow, from: nil)) else {
                return event
            }

            // 滚轮交给帮助页的外层 NSScrollView，避免 AVPlayerView 内部把它解释为进度调整。
            self.enclosingScrollView?.scrollWheel(with: event)
            return nil
        }
    }

    override func scrollWheel(with event: NSEvent) {
        // 作为事件监视器失效时的兜底：垂直滚轮不能在播放器内部调整进度。
        guard event.scrollingDeltaY == 0 else { return }
        super.scrollWheel(with: event)
    }

    private func removeScrollMonitor() {
        if let scrollMonitor {
            NSEvent.removeMonitor(scrollMonitor)
            self.scrollMonitor = nil
        }
    }
}

private struct HelpMoviePlayer: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> HelpMoviePlayerView {
        let view = HelpMoviePlayerView()
        view.controlsStyle = .inline
        view.videoGravity = .resizeAspect
        // 隐藏原生倍速菜单，短片仅保留播放、暂停和进度控制。
        view.speeds = []
        return view
    }

    func updateNSView(_ view: HelpMoviePlayerView, context: Context) {
        if view.player !== player {
            view.player = player
        }
    }

    static func dismantleNSView(_ view: HelpMoviePlayerView, coordinator: ()) {
        view.player?.pause()
        view.player = nil
    }
}
