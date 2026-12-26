import SwiftUI
import AppKit

enum TrayLayout {
    /// 中日文较短；字母语言的按钮和徽章更长，默认再放宽一截。
    static let compactWidth: CGFloat = 460
    static let alphabeticWidth: CGFloat = 520
    static var width: CGFloat {
        switch L10n.language {
        case .zhCN, .zhTW, .ja, .ko: compactWidth
        default: alphabeticWidth
        }
    }
    // 首帧按带容量和整盘卡片估高，随后以实际内容为准。
    static let cardHeight: CGFloat = 144
    static let cardGap: CGFloat = 10
    static let emptyListHeight: CGFloat = 176
    /// 默认露出两张卡。拖底部最多拉到主窗口默认高度。
    static let visibleCardLimit = 2
    static let maxPanelHeight = WindowLayout.minHeight
    static let cornerRadius: CGFloat = 16
    static let resizeStripHeight: CGFloat = 10

    static var defaultListHeight: CGFloat {
        listHeight(deviceCount: visibleCardLimit, limit: visibleCardLimit)
    }

    static func chromeHeight() -> CGFloat {
        let chrome: CGFloat = 10 + 22 + 4 + 14 + 8
        let divider: CGFloat = 1
        let padding: CGFloat = 2 * 10
        let actionRow: CGFloat = 22
        let stackGap: CGFloat = 12
        return chrome + divider + padding + actionRow + stackGap
    }

    /// 列表区上限：整块托盘不超过主窗口默认高度。
    static var maxListHeight: CGFloat {
        max(maxPanelHeight - chromeHeight(), defaultListHeight)
    }

    static func needsScroll(_ deviceCount: Int) -> Bool {
        needsScroll(deviceCount: deviceCount, listHeight: defaultListHeight)
    }

    static func needsScroll(deviceCount: Int, listHeight: CGFloat, contentHeight: CGFloat = 0) -> Bool {
        let content = contentHeight > 1 ? contentHeight : contentListHeight(deviceCount)
        return content > listHeight + 0.5
    }

    static func contentListHeight(_ deviceCount: Int) -> CGFloat {
        listHeight(deviceCount: deviceCount, limit: .max)
    }

    static func listHeight(deviceCount: Int) -> CGFloat {
        listHeight(deviceCount: deviceCount, limit: visibleCardLimit)
    }

    static func listHeight(deviceCount: Int, limit: Int) -> CGFloat {
        let visible = min(max(deviceCount, 0), limit)
        guard visible > 0 else { return emptyListHeight }
        return CGFloat(visible) * cardHeight + CGFloat(visible - 1) * cardGap
    }

    /// 首帧按列表区估高，避免 NSHostingView 还没报尺寸时面板被压成一条。
    /// `listHeight` 有值时用用户拖过的视口，否则仍按默认两张卡。
    static func estimatedHeight(deviceCount: Int, listHeight: CGFloat? = nil) -> CGFloat {
        let cards: CGFloat
        if deviceCount == 0 {
            cards = emptyListHeight
        } else {
            cards = listHeight ?? Self.listHeight(deviceCount: deviceCount)
        }
        return chromeHeight() + cards
    }
}

/// 列表区可拖高度：最少默认两张（设备更少时贴内容），整块托盘最多拉到主窗口默认高度。
/// 有实测堆叠高度时按真实卡片换算，避免估高把视口撑出空白。
enum TrayListResize {
    static func minListHeight(deviceCount: Int, contentHeight: CGFloat = 0) -> CGFloat {
        slotHeight(TrayLayout.visibleCardLimit, contentHeight: contentHeight, deviceCount: deviceCount)
    }

    static func maxListHeight(deviceCount: Int, contentHeight: CGFloat = 0) -> CGFloat {
        let content = contentHeight > 1
            ? contentHeight
            : TrayLayout.contentListHeight(deviceCount)
        let lo = minListHeight(deviceCount: deviceCount, contentHeight: contentHeight)
        return max(lo, min(content, TrayLayout.maxListHeight))
    }

    static func clamp(_ height: CGFloat, deviceCount: Int, contentHeight: CGFloat = 0) -> CGFloat {
        let lo = minListHeight(deviceCount: deviceCount, contentHeight: contentHeight)
        let hi = maxListHeight(deviceCount: deviceCount, contentHeight: contentHeight)
        return min(max(height, lo), hi)
    }

    static func canResize(deviceCount: Int, contentHeight: CGFloat = 0) -> Bool {
        maxListHeight(deviceCount: deviceCount, contentHeight: contentHeight)
            - minListHeight(deviceCount: deviceCount, contentHeight: contentHeight) > 0.5
    }

    /// 打开托盘时的视口：有用户高度就夹进当前范围，没有就用最小默认。
    static func restoredListHeight(
        preferred: CGFloat?,
        deviceCount: Int,
        contentHeight: CGFloat = 0
    ) -> CGFloat {
        let fallback = minListHeight(deviceCount: deviceCount, contentHeight: contentHeight)
        return clamp(preferred ?? fallback, deviceCount: deviceCount, contentHeight: contentHeight)
    }

    /// 用整列实测高度反推单卡，再按要露出的张数还原视口。
    static func slotHeight(_ visibleLimit: Int, contentHeight: CGFloat, deviceCount: Int) -> CGFloat {
        let fallback = TrayLayout.listHeight(deviceCount: deviceCount, limit: visibleLimit)
        guard deviceCount > 0, contentHeight > 1 else { return fallback }
        let gaps = CGFloat(max(deviceCount - 1, 0)) * TrayLayout.cardGap
        let card = max(contentHeight - gaps, 0) / CGFloat(deviceCount)
        let visible = min(max(visibleLimit, 0), deviceCount)
        guard visible > 0 else { return fallback }
        return CGFloat(visible) * card + CGFloat(max(visible - 1, 0)) * TrayLayout.cardGap
    }
}

struct TrayListMeasurement: Equatable {
    let deviceCount: Int
    let height: CGFloat
}

@MainActor
final class TrayMetrics: ObservableObject {
    // 内容和视口一起发布，避免把上一次折叠的高度配给新卡片。
    private struct Viewport {
        var measurement: TrayListMeasurement?
        var height: CGFloat
    }

    @Published private var viewport = Viewport(height: TrayLayout.defaultListHeight)
    var listHeight: CGFloat {
        get { viewport.height }
        set { viewport.height = newValue }
    }
    var contentHeight: CGFloat { viewport.measurement?.height ?? 0 }
    var preferredListHeight: CGFloat?

    func prepareForShow(deviceCount: Int) {
        let measurement = viewport.measurement
        restore(deviceCount: deviceCount, measurement: measurement?.deviceCount == deviceCount ? measurement : nil)
    }

    func apply(_ measurement: TrayListMeasurement) {
        guard measurement.height > 1 else { return }
        if measurement.deviceCount == viewport.measurement?.deviceCount,
           abs(measurement.height - contentHeight) <= 0.5 { return }
        restore(deviceCount: measurement.deviceCount, measurement: measurement)
    }

    private func restore(deviceCount: Int, measurement: TrayListMeasurement?) {
        let height = TrayListResize.restoredListHeight(
            preferred: preferredListHeight,
            deviceCount: deviceCount,
            contentHeight: measurement?.height ?? 0
        )
        viewport = Viewport(measurement: measurement, height: height)
    }
}

enum TrayPanelPlacement {
    /// 贴菜单栏下沿。留 2pt 给面板阴影，再大就像飘着。
    static let gap: CGFloat = 2
    static let screenPad: CGFloat = 8

    /// 顶边钉在按钮下沿。高度变化只往下长，水平以按钮为中心，出屏才平移。
    static func origin(button: CGRect, size: CGSize, visible: CGRect) -> CGPoint {
        let minX = visible.minX + screenPad
        let maxX = max(minX, visible.maxX - size.width - screenPad)
        let x = min(max(button.midX - size.width / 2, minX), maxX)
        let attachY = min(button.minY, visible.maxY)
        let y = attachY - gap - size.height
        return CGPoint(x: x, y: max(visible.minY + screenPad, y))
    }
}

enum TrayPanelDismissal {
    static let statusItemHitTestSlop: CGFloat = 4

    static func shouldDismiss(at point: CGPoint, panelFrame: CGRect, statusItemFrame: CGRect?) -> Bool {
        let expandedStatusItemFrame = statusItemFrame?.insetBy(
            dx: -statusItemHitTestSlop,
            dy: -statusItemHitTestSlop
        )
        if let expandedStatusItemFrame, expandedStatusItemFrame.contains(point) { return false }
        return !panelFrame.contains(point)
    }
}

enum TrayBatchAvailability {
    static func canMountUnmounted(_ devices: [NTFSDevice]) -> Bool {
        devices.contains(where: \.needsMount)
    }

    static func canMountReadOnly(_ devices: [NTFSDevice]) -> Bool {
        devices.contains { !$0.needsMount && $0.isReadOnly }
    }

    static func canRestore(_ devices: [NTFSDevice]) -> Bool {
        devices.contains(where: \.isReadWrite)
    }

    static func canUnmount(_ devices: [NTFSDevice]) -> Bool {
        devices.contains { !$0.needsMount }
    }

    static func canEject(_ devices: [NTFSDevice]) -> Bool {
        !devices.isEmpty
    }
}

private struct TraySizeKey: PreferenceKey {
    static let defaultValue = CGSize.zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next.width > 0, next.height > 0 { value = next }
    }
}

struct TrayPopoverRoot: View {
    @ObservedObject var model: AppModel
    @ObservedObject var metrics: TrayMetrics
    var onSize: (CGSize) -> Void

    var body: some View {
        // 等窗口跟上内容高度时也固定顶边，展开只从底部露出新卡片。
        TrayPopoverView()
            .background {
                GeometryReader { geo in
                    Color.clear.preference(key: TraySizeKey.self, value: geo.size)
                }
            }
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
            .environmentObject(model)
            .environmentObject(metrics)
            .onPreferenceChange(TraySizeKey.self) { size in
                guard size.width > 1, size.height > 1 else { return }
                onSize(size)
            }
    }
}

extension NSHostingView where Content == TrayPopoverRoot {
    func prepareForTrayDisplay() -> CGSize {
        let model = rootView.model
        let metrics = rootView.metrics
        let count = model.cardPresentation.cards.count
        metrics.prepareForShow(deviceCount: count)

        // 面板会复用。先让当前语言和列表视口参与布局，再取不受上次窗口高度限制的理想尺寸。
        layoutSubtreeIfNeeded()
        let height = intrinsicContentSize.height
        if height.isFinite, height > 1 {
            return CGSize(width: TrayLayout.width, height: height)
        }
        return CGSize(
            width: TrayLayout.width,
            height: TrayLayout.estimatedHeight(
                deviceCount: count,
                listHeight: count == 0 ? nil : metrics.listHeight
            )
        )
    }
}

/// 菜单栏里的压缩设备页：同一套标题栏零件、分隔线、页头和设备卡。
struct TrayPopoverView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var metrics: TrayMetrics
    @State private var mainWindowVisible = false

    private var showsTrayAlert: Bool {
        model.alert != nil && !model.isMainWindowVisible
    }

    var body: some View {
        Group {
            if showsTrayAlert, let alert = model.alert, alert.mountTimeoutVolume != nil {
                // 直接用面板承载卡片，单卷时也能随本地化文本撑开高度。
                MountTimeoutCard(alert: alert)
                    .padding(22)
                    .frame(width: TrayLayout.width)
            } else {
                trayContent.dialogBackgroundLocked(showsTrayAlert)
            }
        }
        .fixedSize(horizontal: true, vertical: true)
        .id(model.languageStamp)
        .background { SkinBackground(surface: .tray) }
        .clipShape(RoundedRectangle(cornerRadius: TrayLayout.cornerRadius, style: .continuous))
        .standardAppAlert($model.alert, enabled: showsTrayAlert)
    }

    private var trayContent: some View {
        VStack(spacing: 0) {
            chrome
            Divider()
            VStack(alignment: .leading, spacing: 12) {
                DeviceBatchActions(compact: true) {
                    Task { await model.refreshDevices(applyAutoMount: false, background: false) }
                }
                .frame(maxWidth: .infinity)
                deviceList
            }
            .environment(\.quietDeviceChrome, mainWindowVisible)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        .frame(width: TrayLayout.width)
    }

    private var chrome: some View {
        ChromeControls {
            ChromeIconButton(
                system: "cup.and.saucer.fill",
                title: SleepChrome.title(model.settings.sleepMode),
                active: model.settings.sleepMode != .off,
                tint: SleepChrome.tint(model.settings.sleepMode)
            ) {
                model.cycleSleep()
            }
            .disabled(model.protectLocked)
            ChromeProtectButton()
            ChromeIconButton(
                system: "macwindow",
                title: L10n.t("tray.showMainWindow"),
                active: mainWindowVisible,
                tint: .blue
            ) {
                revealMainWindow(on: model.trayMainWindowTab)
            }
            .onAppear { mainWindowVisible = model.isMainWindowVisible }
            // 托盘面板会复用，每次重新获取焦点时都要同步窗口状态。
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
                mainWindowVisible = model.isMainWindowVisible
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { _ in
                mainWindowVisible = model.isMainWindowVisible
            }
            ChromeIconButton(
                system: "power",
                title: L10n.t("tray.quit"),
                active: model.quitConfirmOpen,
                tint: Palette.error
            ) {
                model.requestQuit()
            }
            if model.hasSkins {
                ChromeSkinsButton {
                    revealMainWindow(on: .skins)
                }
                .disabled(model.quitPhase != .idle || model.hasPresentedDialog)
            }
            ChromeThemeButton()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private func revealMainWindow(on tab: AppTab) {
        TrayController.shared.dismiss()
        // 唤出已有窗口和重建窗口都应首帧直达目标页，不播放窗口内的切页动画。
        if tab != model.tab {
            withTransaction(\.disablesAnimations, true) { model.setTab(tab) }
        }
        model.revealMainWindow()
    }

    @ViewBuilder
    private var deviceList: some View {
        if model.cardPresentation.cards.isEmpty {
            emptyState
        } else if TrayListResize.canResize(deviceCount: model.cardPresentation.cards.count) {
            // 等新卡片量好再换视口，避免按旧总高和新数量反推一次错误的高度。
            let listHeight = metrics.listHeight
            let scrolls = TrayLayout.needsScroll(
                deviceCount: model.cardPresentation.cards.count,
                listHeight: listHeight,
                contentHeight: metrics.contentHeight
            )
            // 和外层 18pt 对冲，滑条贴面板右缘，卡片仍留在内边距里。
            ScrollView(.vertical) {
                cards
                    .padding(.horizontal, 18)
            }
            .scrollIndicators(scrolls ? .visible : .hidden, axes: .vertical)
            .scrollDisabled(!scrolls)
            .frame(height: listHeight)
            .padding(.horizontal, -18)
            .animation(nil, value: listHeight)
        } else {
            cards
        }
    }

    private var cards: some View {
        let count = model.cardPresentation.cards.count
        return VStack(spacing: TrayLayout.cardGap) {
            DeviceCardRows(density: .tray, presentation: model.cardPresentation)
        }
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: TrayListMeasurement.self) { proxy in
            TrayListMeasurement(deviceCount: count, height: proxy.size.height)
        } action: { measurement in
            guard measurement.deviceCount == model.cardPresentation.cards.count else { return }
            metrics.apply(measurement)
        }
        .animation(nil, value: count)
        .animation(nil, value: model.devices.map(\.devicePath))
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            switch model.deviceListAppearance {
            case .formatting:
                FormattingProgressView(hint: model.progressHint)
            case .scanning, .cards:
                ProgressView()
                    .controlSize(.regular)
                    .padding(.bottom, 4)
                Text(L10n.t("devices.scanningState")).font(.headline)
                Text(L10n.t("devices.scanningHint"))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            case .empty:
                Image(systemName: "externaldrive.badge.questionmark")
                    .font(.system(size: 42))
                    .foregroundStyle(.secondary)
                Text(L10n.t("devices.emptyState")).font(.headline)
                Text(L10n.t("devices.emptyHint"))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }
}
