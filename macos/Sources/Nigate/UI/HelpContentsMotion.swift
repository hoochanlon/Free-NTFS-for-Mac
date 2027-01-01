import AppKit
import AVKit
import SwiftUI

/// 0 为收起，1 为展开。目录、正文视口与新旧排版使用同一个可反向的时间轴。
struct HelpContentsMotion {
    static let width: CGFloat = 236
    var phase: CGFloat

    @MainActor
    static func columnWidth(in pane: CGFloat, visible: Bool) -> CGFloat {
        min(HelpMarkdownView.maximumWidth, max(0, pane - (visible ? width : 0)))
    }

    private func smooth(_ value: CGFloat) -> CGFloat {
        let t = min(1, max(0, value))
        return t * t * (3 - 2 * t)
    }

    var inset: CGFloat { Self.width * smooth(phase) }

    // 前后各留 30% 只平移，避免整段动画都能看到两份文字。
    func snapshotOpacity(wasVisible: Bool?) -> Double {
        guard let wasVisible else { return 0 }
        let fraction = smooth((phase - 0.3) / 0.4)
        return Double(wasVisible ? fraction : 1 - fraction)
    }
}

/// 只缓存当前正文视口，不复制整篇手册，也不把目录、滚动条或皮肤背景拍进去。
@MainActor
final class HelpDocumentViewport {
    weak var marker: NSView?
    var readingPosition: HelpReadingPosition?

    func snapshot() -> NSImage? {
        guard let clip = marker?.enclosingScrollView?.contentView, clip.window != nil,
              !clip.bounds.isEmpty, !containsLiveMedia(clip),
              let bitmap = clip.bitmapImageRepForCachingDisplay(in: clip.bounds) else { return nil }
        clip.cacheDisplay(in: clip.bounds, to: bitmap)
        let image = NSImage(size: clip.bounds.size)
        image.addRepresentation(bitmap)
        return image
    }

    // AVPlayer 的画面可能不在 AppKit 绘制的位图中。可见的动态媒体只做平移。
    private func containsLiveMedia(_ view: NSView) -> Bool {
        guard !view.isHidden, !view.visibleRect.isEmpty else { return false }
        if view is AVPlayerView || (view as? NSImageView)?.animates == true { return true }
        return view.subviews.contains { containsLiveMedia($0) }
    }

    struct Marker: NSViewRepresentable {
        let viewport: HelpDocumentViewport

        func makeNSView(context: Context) -> NSView {
            let marker = NSView()
            viewport.marker = marker
            return marker
        }

        func updateNSView(_ nsView: NSView, context: Context) {}
    }
}

struct HelpDocumentSnapshot {
    let image: NSImage
    let wasVisible: Bool
    let position: HelpReadingPosition?
}

/// 在 ScrollView 内淡入排好版的正文，右侧滚动条不参与淡化。
struct HelpDocumentFade: ViewModifier, Animatable {
    nonisolated var motion: HelpContentsMotion
    let wasVisible: Bool?

    nonisolated var animatableData: CGFloat {
        get { motion.phase }
        set { motion.phase = newValue }
    }

    func body(content: Content) -> some View {
        content.opacity(1 - motion.snapshotOpacity(wasVisible: wasVisible))
    }
}

struct HelpReadingSplit<Outline: View>: ViewModifier, Animatable {
    nonisolated var motion: HelpContentsMotion
    let snapshot: HelpDocumentSnapshot?
    let hasSkin: Bool
    let outline: Outline

    nonisolated var animatableData: CGFloat {
        get { motion.phase }
        set { motion.phase = newValue }
    }

    func body(content: Content) -> some View {
        // 快照和正文都按当前视口中心对齐，分隔线移动多少，正文中心就移动一半。
        content
            .overlay {
                if let snapshot {
                    Image(nsImage: snapshot.image)
                        .fixedSize()
                        .opacity(motion.snapshotOpacity(wasVisible: snapshot.wasVisible))
                        // 两层预乘后的颜色直接相加。同一块黑色卡片在中间帧不会透出白底。
                        .blendMode(.plusLighter)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .transition(.identity)
                }
            }
            .compositingGroup()
            .background(Color(nsColor: .textBackgroundColor).opacity(hasSkin ? 0.55 : 1))
            .clipped()
            .padding(.leading, motion.inset)
            .overlay(alignment: .leading) {
                outline
                    .frame(width: HelpContentsMotion.width)
                    .offset(x: motion.inset - HelpContentsMotion.width)
            }
            .clipped()
    }
}
