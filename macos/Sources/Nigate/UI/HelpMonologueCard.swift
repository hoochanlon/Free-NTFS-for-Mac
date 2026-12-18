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
    // 让正文从命中测试开始就接收垂直滚动，包括触控板零位移的起止帧。
    // 不让 AVKit 内部的进度条先接收滚轮，也不拦截窗口中其他区域的事件。
    private func scrollsArticle(_ event: NSEvent) -> Bool {
        event.scrollingDeltaY != 0 || event.scrollingDeltaX == 0
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if let event = NSApp.currentEvent, event.type == .scrollWheel, scrollsArticle(event) {
            return nil
        }
        return super.hitTest(point)
    }

    override func scrollWheel(with event: NSEvent) {
        // 已锁定接收者的连续手势交给外层正文 ScrollView，避免 AVKit 把它
        // 解释为进度或倍速操作；横向滚动仍保留原生行为。
        guard scrollsArticle(event) else {
            super.scrollWheel(with: event)
            return
        }
        forwardArticleScroll(event)
    }

    private func forwardArticleScroll(_ event: NSEvent) {
        if let scrollView = enclosingScrollView {
            scrollView.scrollWheel(with: event)
            return
        }

        // SwiftUI 重新布局时 enclosingScrollView 可能暂时为空，沿响应链查找
        // 外层 NSScrollView，避免连续手势的某一帧被播放器吞掉。
        var responder = nextResponder
        while let current = responder {
            if let scrollView = current as? NSScrollView {
                scrollView.scrollWheel(with: event)
                return
            }
            responder = current.nextResponder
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
