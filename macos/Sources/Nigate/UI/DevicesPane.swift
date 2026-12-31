import SwiftUI
import AppKit

struct DevicesPane: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var cardAnimation: Animation? {
        guard !reduceMotion, model.tab == .devices, model.isMainWindowVisible else { return nil }
        switch model.cardPresentation.motion {
        case .arrival: return .easeOut(duration: 0.20)
        case .eject: return .easeInOut(duration: 0.16)
        case .disconnect: return .easeInOut(duration: 0.12)
        case .crossfade: return .easeInOut(duration: 0.18)
        case nil: return nil
        }
    }

    var body: some View {
        let presentation = model.cardPresentation
        VStack(alignment: .leading, spacing: 12) {
            DevicePaneHeader {
                Task { await model.refreshDevices(background: false) }
            }
            ZStack {
                if presentation.cards.isEmpty {
                    emptyState.transition(.opacity)
                } else {
                    ScrollView {
                        VStack(spacing: 10) {
                            DeviceCardRows(density: .full, presentation: presentation)
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 12)
                    }
                    .padding(.horizontal, -18)
                    .transition(.opacity)
                    .zIndex(1)
                }
            }
            // 只修改整盘事件所在的事务，不给普通扫描、容量刷新和拖动排序附加动画。
            .transaction(value: model.mainCardRevision) { transaction in
                guard !transaction.disablesAnimations else { return }
                transaction.animation = cardAnimation
            }
        }
        .padding(18)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Spacer()
            switch model.deviceListAppearance {
            case .formatting:
                FormattingProgressView(hint: model.progressHint)
                    .padding(.horizontal, 24)
            case .scanning:
                ProgressView()
                    .controlSize(.regular)
                    .padding(.bottom, 4)
                Text(L10n.t("devices.scanningState")).font(.headline)
                Text(L10n.t("devices.scanningHint"))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            case .empty, .cards:
                if let hint = model.progressHint {
                    ProgressView()
                        .controlSize(.regular)
                        .padding(.bottom, 4)
                    Text(hint)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                } else {
                    Image(systemName: "externaldrive.badge.questionmark").font(.system(size: 42)).foregroundStyle(.secondary)
                    Text(L10n.t("devices.emptyState")).font(.headline)
                    Text(L10n.t("devices.emptyHint")).foregroundStyle(.secondary)
                        .background {
                            if model.canUnlockLiteSkins {
                                LiteSkinKeys(model: model).allowsHitTesting(false)
                            }
                        }
                }
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

// 只跟踪两条连招的有效前缀。使用 macOS 虚拟键码，中文输入法下也能直接按键。
struct LiteSkinCombo {
    private enum Key: UInt16 {
        case down = 125, right = 124, a = 0, s = 1, d = 2, j = 38
    }
    private static let moves: [[Key]] = [[.down, .right, .down, .right, .a], [.s, .d, .s, .d, .j]]
    private static let maxPressInterval: TimeInterval = 0.2
    private var prefix: [Key] = []
    private var lastPress: TimeInterval = 0

    enum Result { case ignored, matching, unlocked }

    mutating func press(_ code: UInt16, at time: TimeInterval) -> Result {
        guard let key = Key(rawValue: code) else {
            prefix.removeAll()
            return .ignored
        }
        if time < lastPress || time > lastPress + Self.maxPressInterval { prefix.removeAll() }
        lastPress = time
        prefix.append(key)
        // 输错时保留仍能作为开头的后缀，例如 SDSDSD 后仍能接 J。
        while !prefix.isEmpty {
            if Self.moves.contains(prefix) {
                prefix.removeAll()
                return .unlocked
            }
            if Self.moves.contains(where: { $0.starts(with: prefix) }) { return .matching }
            prefix.removeFirst()
        }
        return .ignored
    }
}

/// 只随主窗口的空卷提示挂载，不要求用户先点击提示或切换键盘焦点。
private struct LiteSkinKeys: NSViewRepresentable {
    let model: AppModel

    final class Anchor: NSView {
        var monitor: Any?
        var combo = LiteSkinCombo()

        @objc func lostFocus(_ notification: Notification) {
            combo = LiteSkinCombo()
        }
    }

    func makeNSView(context: Context) -> Anchor {
        let anchor = Anchor()
        NotificationCenter.default.addObserver(
            anchor, selector: #selector(Anchor.lostFocus(_:)), name: NSWindow.didResignKeyNotification, object: nil
        )
        anchor.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak anchor, weak model] event in
            guard let anchor, let model else { return event }
            guard let window = anchor.window, event.window === window, window.isKeyWindow,
                  window.attachedSheet == nil, !(window.firstResponder is NSText),
                  model.canUnlockLiteSkins,
                  event.modifierFlags.isDisjoint(with: [.command, .option, .control]) else {
                anchor.combo = LiteSkinCombo()
                return event
            }
            guard !event.isARepeat else { return event }
            switch anchor.combo.press(event.keyCode, at: event.timestamp) {
            case .ignored: return event
            case .matching: return nil
            case .unlocked:
                model.unlockLiteSkins()
                return nil
            }
        }
        return anchor
    }

    func updateNSView(_ nsView: Anchor, context: Context) {}

    static func dismantleNSView(_ nsView: Anchor, coordinator: ()) {
        if let monitor = nsView.monitor { NSEvent.removeMonitor(monitor) }
        NotificationCenter.default.removeObserver(nsView, name: NSWindow.didResignKeyNotification, object: nil)
    }
}

struct FormattingProgressView: View {
    let hint: String?

    var body: some View {
        VStack(spacing: 8) {
            ProgressView()
                .controlSize(.regular)
                .padding(.bottom, 4)
            Text(L10n.t("status.formatting")).font(.headline)
            if let hint {
                Text(hint)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

/// 主窗口页首和托盘批量操作共用，朗读使用当前语言的完整译文。
struct PaneActionButton: View {
    let key: String
    let systemImage: String
    var customImage: NSImage? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text(L10n.paneActionTitle(key))
            } icon: {
                if let customImage {
                    Image(nsImage: customImage)
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 16, height: 16)
                } else {
                    Image(systemName: systemImage)
                }
            }
        }
        .accessibilityLabel(L10n.t(key))
    }
}

struct DevicePaneHeader: View {
    var onRefresh: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(L10n.t("devices.title"))
                .font(.title2.weight(.semibold))
                .layoutPriority(1)
            Spacer(minLength: 8)
            DeviceBatchActions(compact: false, onRefresh: onRefresh)
        }
    }
}

struct DeviceBatchActions: View {
    @EnvironmentObject private var model: AppModel
    var compact: Bool
    var onRefresh: () -> Void

    var body: some View {
        if model.devices.isEmpty {
            EmptyView()
        } else if compact {
            // 优先保留图文；窄托盘先省略批量图标，再收紧内边距，极窄时才换行。
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) { buttons }
                    .labelStyle(DeviceChipLabelStyle())
                HStack(spacing: 4) { buttons }
                    .labelStyle(.titleOnly)
                TrayBatchLayout { buttons }
                    .labelStyle(.titleOnly)
                    .buttonStyle(DeviceChipButtonStyle(horizontalPad: 3))
            }
            .buttonStyle(DeviceChipButtonStyle(horizontalPad: 6))
            .controlSize(.regular)
            .fixedSize(horizontal: false, vertical: true)
        } else {
            DeviceActionRows(tray: false) { buttons }
                .modifier(WindowActionChrome(nativeBordered: true))
        }
    }

    @ViewBuilder
    private var buttons: some View {
        let refresh = L10n.t("devices.refreshDevices")
        Button(action: onRefresh) {
            Image(systemName: "arrow.clockwise")
                .frame(minWidth: compact ? 22 : nil)
        }
        .accessibilityLabel(refresh)
        .disabled(model.isScanningDevices || !model.acceptsDeviceInput || !model.busyDisks.isEmpty
                  || !model.deviceReservations.isEmpty)
        if TrayBatchAvailability.canMountUnmounted(model.devices) {
            confirmedBatch(.mount, "externaldrive", "devices.mountAllDevices")
        }
        if TrayBatchAvailability.canMountReadOnly(model.devices) {
            confirmedBatch(.mount, "pencil.and.outline", "devices.mountAll")
        }
        if TrayBatchAvailability.canRestore(model.devices) {
            confirmedBatch(.restore, "eye", "devices.restoreAllReadOnly")
        }
        if TrayBatchAvailability.canUnmount(model.devices) {
            confirmedBatch(.unmount, "eject", "devices.unmountAll")
        }
        if TrayBatchAvailability.canEject(model.devices) {
            confirmedBatch(.eject, "externaldrive.badge.xmark", "devices.ejectAll")
        }
    }

    private func confirmedBatch(_ action: DeviceAction, _ icon: String, _ key: String) -> some View {
        PaneActionButton(key: key, systemImage: icon) {
            model.runBatch(action, title: L10n.t(key), symbol: icon)
        }
        .disabled(!model.canStartBatch(action))
    }
}

/// 每个按钮按完整图文的宽度排版。先确定最少行数，再尽量避免最后一行只剩一个按钮。
struct TrayBatchLayout: Layout {
    private let columnGap: CGFloat
    private let rowGap: CGFloat = 6

    init(columnGap: CGFloat = 4) {
        self.columnGap = columnGap
    }

    struct Row {
        let indices: Range<Int>
        let size: CGSize
    }

    func rows(for sizes: [CGSize], width: CGFloat) -> [Row] {
        func wrap(limit: Int) -> [Row] {
            var result: [Row] = []
            var start = 0
            while start < sizes.count {
                var size = sizes[start]
                var end = start + 1
                while end < sizes.count, end - start < limit,
                      size.width + columnGap + sizes[end].width <= width {
                    size.width += columnGap + sizes[end].width
                    size.height = max(size.height, sizes[end].height)
                    end += 1
                }
                result.append(Row(indices: start..<end, size: size))
                start = end
            }
            return result
        }

        let packed = wrap(limit: sizes.count)
        guard packed.count > 1 else { return packed }
        let balanced = wrap(limit: (sizes.count + packed.count - 1) / packed.count)
        return balanced.count == packed.count ? balanced : packed
    }

    func makeCache(subviews: Subviews) -> [CGSize] {
        subviews.map { $0.sizeThatFits(.unspecified) }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGSize]) -> CGSize {
        let rows = rows(for: cache, width: proposal.width ?? .infinity)
        let gaps = CGFloat(max(0, rows.count - 1)) * rowGap
        return CGSize(
            width: rows.map(\.size.width).max() ?? 0,
            height: rows.reduce(gaps) { $0 + $1.size.height }
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGSize]) {
        var y = bounds.minY
        for row in rows(for: cache, width: bounds.width) {
            var x = bounds.midX - row.size.width / 2
            for index in row.indices {
                let center = CGPoint(x: x, y: y + row.size.height / 2)
                subviews[index].place(at: center, anchor: .leading, proposal: .unspecified)
                x += cache[index].width + columnGap
            }
            y += row.size.height + rowGap
        }
    }
}

/// 按实际图文宽度选择尺寸。放不下时先收紧图文，再省略图标、按完整标题分行。
struct DeviceActionRows<Content: View>: View {
    let tray: Bool
    @ViewBuilder let content: Content

    var body: some View {
        let compactSize: ControlSize = tray ? .small : .regular
        let compactSpacing: CGFloat = tray ? 8 : 4
        ViewThatFits(in: .horizontal) {
            if tray {
                HStack(spacing: compactSpacing) { content }
                    .labelStyle(DeviceChipLabelStyle())
                    .controlSize(.regular)
            } else {
                HStack(spacing: 8) { content }
                    .labelStyle(.titleAndIcon)
                    .controlSize(.large)
            }
            HStack(spacing: compactSpacing) { content }
                .labelStyle(DeviceChipLabelStyle())
                .controlSize(compactSize)
            TrayBatchLayout(columnGap: compactSpacing) { content }
                .labelStyle(.titleOnly)
                .controlSize(compactSize)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 紧凑图文按钮：图标贴着标题，比系统 titleAndIcon 更省宽度。
private struct DeviceChipLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
            configuration.title
        }
    }
}

enum DeviceCardDensity {
    case full
    case tray
}

extension EnvironmentValues {
    /// 仅在主窗口与托盘同时显示时，托盘的设备卡片和操作按钮使用弱化配色。
    @Entry var quietDeviceChrome = false
}

struct DeviceActionChrome: ViewModifier {
    let tray: Bool
    var pad: CGFloat = 8

    @ViewBuilder
    func body(content: Content) -> some View {
        if tray {
            content.buttonStyle(DeviceChipButtonStyle(horizontalPad: pad))
        } else {
            content.modifier(WindowActionChrome(nativeBordered: true))
        }
    }
}

/// 托盘始终按原来的图文和内边距测量，主窗口是否可见只改变按钮衬底。
private struct DeviceChipButtonStyle: ButtonStyle {
    let horizontalPad: CGFloat
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize
    @Environment(\.quietDeviceChrome) private var quiet
    @EnvironmentObject private var model: AppModel

    func makeBody(configuration: Configuration) -> some View {
        let compact = controlSize == .small
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let pressed = isEnabled && configuration.isPressed
        configuration.label
            .font(compact ? .system(size: 12) : .body)
            .imageScale(compact ? .small : .medium)
            .padding(.horizontal, compact ? horizontalPad - 2 : horizontalPad)
            .padding(.vertical, compact ? 4 : 5)
            .frame(minHeight: compact ? 26 : 28)
            .contentShape(shape)
            .background {
                if quiet {
                    let fillOpacity = isEnabled ? (pressed ? 0.14 : 0.07) : 0.04
                    shape.fill(Color.primary.opacity(fillOpacity))
                    shape.strokeBorder(Color.primary.opacity(isEnabled ? 0.12 : 0.06))
                } else if model.activeSkinID != nil {
                    WindowSkinButtonBackground(pressed: pressed)
                } else {
                    shape.fill(Color(nsColor: .controlColor))
                        .shadow(color: .black.opacity(0.10), radius: 1, y: 1)
                    if pressed { shape.fill(Color.primary.opacity(0.12)) }
                    shape.strokeBorder(Color.primary.opacity(0.10))
                }
            }
            .opacity(isEnabled ? 1 : 0.45)
    }
}

extension WindowConfirm {
    init?(
        deviceAction action: DeviceAction, on device: NTFSDevice, devices: [NTFSDevice],
        perform: @escaping @MainActor () -> Void
    ) {
        let title: String
        let message: String
        let symbol: String
        let critical: Bool
        var volumeRows: [String] = []
        let confirmTitle: String
        switch action {
        case .eject:
            title = L10n.t("devices.ejectConfirm", ["disk": device.parentDisk])
            message = device.ejectConfirmationMessage
            volumeRows = device.wholeDiskVolumeRows(in: devices)
            confirmTitle = L10n.t("devices.ejectDevice")
            symbol = "externaldrive.badge.xmark"
            critical = true
        case .repair:
            title = L10n.t("devices.repairConfirm", ["name": device.volumeName])
            message = L10n.t("devices.repairConfirmNote")
            confirmTitle = L10n.t("devices.repair")
            symbol = "wrench.and.screwdriver"
            critical = false
        case .format:
            title = L10n.t("devices.formatConfirm", ["disk": device.parentDisk])
            message = device.formatConfirmationMessage
            volumeRows = device.wholeDiskVolumeRows(in: devices)
            confirmTitle = L10n.t("devices.eraseDisk")
            symbol = "exclamationmark.triangle.fill"
            critical = true
        default:
            return nil
        }
        self.init(
            title: title,
            message: message,
            volumeRows: volumeRows,
            prefersWideLayout: action == .repair,
            symbol: symbol,
            critical: critical,
            confirmTitle: confirmTitle,
            cancellationNotice: DeviceNotice(action, on: device, devices: devices),
            deviceAction: action,
            action: perform
        )
    }
}

struct RenameSheet: View {
    @EnvironmentObject private var model: AppModel
    let device: NTFSDevice
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            DialogHeader(title: L10n.t("devices.renameTitle"), message: L10n.t("devices.renameNote"))
            TextField(L10n.t("devices.renamePlaceholder"), text: $name)
                .modifier(SheetTextFieldChrome())
            HStack {
                Spacer()
                Button(L10n.t("dialog.cancel")) { model.cancelRename() }
                    .keyboardShortcut(.cancelAction)
                Button(L10n.t("dialog.confirm")) {
                    model.renameDevice = nil
                    model.perform(.rename, on: device, extra: name, confirmed: true)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .controlSize(.large)
        }
        .padding(20)
        .frame(width: 420)
        .onAppear { name = device.volumeName }
    }
}
