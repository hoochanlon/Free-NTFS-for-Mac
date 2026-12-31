import SwiftUI
import AppKit

struct DeviceCardRows: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var drag = CardDragSession()
    let density: DeviceCardDensity
    // 首尾盘交叉淡化时，退场的列表沿用最后一帧，不再读取已经清空的设备集合。
    let presentation: DeviceCardPresentation

    var body: some View {
        let siblings = presentation.cards.map(\.id)
        ForEach(presentation.cards, id: \.parentDisk) { card in
            let held = presentation.holds[card.parentDisk] != nil
            row(card, siblings: siblings)
                .disabled(held)
                .allowsHitTesting(!held)
                .accessibilityHidden(held)
                .transition(density == .full ? .asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 6)), removal: .opacity
                ) : .identity)
        }
    }

    @ViewBuilder
    private func row(_ card: DeviceFleetStatus.Card, siblings: [String]) -> some View {
        switch card {
        case .volume(let device):
            DeviceCard(device: device, density: density, showsHandle: siblings.count > 1)
                .modifier(CardReordering(id: card.id, title: device.volumeName, siblings: siblings, drag: drag))
        case .disk(let group):
            if group.isCollapsed {
                CollapsedDiskCard(group: group, density: density) {
                    model.toggleDisk(group.disk)
                }
                .modifier(CardReordering(id: group.disk, title: group.disk, siblings: siblings, drag: drag))
            } else {
                ExpandedDiskCard(group: group, density: density)
                    .modifier(CardReordering(id: group.disk, title: group.disk, siblings: siblings, drag: drag))
            }
        }
    }
}

private extension DeviceFleetStatus.DiskGroup {
    var headerBadges: [String] {
        headerBadges(volumeLabel: L10n.t("devices.volumesBadge"))
    }
}

private struct DiskCardHeader: View {
    @EnvironmentObject private var model: AppModel
    let group: DeviceFleetStatus.DiskGroup
    let density: DeviceCardDensity

    var body: some View {
        let markerColor: Color = group.isMixed ? .purple : .blue
        let titleFont = VolumeCardChrome(isGroup: true, density: density).titleFont
        let labels = group.headerBadges
        HStack {
            Image(systemName: "externaldrive.fill")
                .foregroundStyle(markerColor)
            Text(verbatim: group.disk)
                .font(titleFont)
                .fixedSize()
            if labels.isEmpty {
                Spacer(minLength: 0)
            } else {
                DiskFilesystemBadges(labels: labels, color: markerColor, density: density)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text(verbatim: group.wholeDiskBytes.map(CapacityText.bytes) ?? "—")
                .font(titleFont.weight(.regular).monospacedDigit())
                .foregroundStyle(.secondary)
                .fixedSize()
            Image(systemName: group.isCollapsed ? "chevron.right" : "chevron.down")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        .padding(.leading, model.cardPresentation.cards.count > 1 ? CardReordering.handleSpace : 0)
    }
}

private struct ExpandedDiskCard: View {
    @EnvironmentObject private var model: AppModel
    // 子卷只在本盘内拖动，不与外框或其他盘的落点竞争。
    @StateObject private var volumeDrag = CardDragSession()
    let group: DeviceFleetStatus.DiskGroup
    let density: DeviceCardDensity

    var body: some View {
        let siblings = group.volumes.map(\.devicePath)
        VStack(alignment: .leading, spacing: 0) {
            Button {
                model.toggleDisk(group.disk)
            } label: {
                DiskCardHeader(group: group, density: density)
                    .padding(14)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: ([group.disk] + group.headerBadges).joined(separator: ", ")))
            .accessibilityHint(Text(L10n.t("devices.collapseDisk", ["disk": group.disk])))

            VStack(spacing: 0) {
                ForEach(group.volumes) { device in
                    Divider().padding(.horizontal, 14)
                    DeviceCard(device: device, density: density, isChild: true, showsHandle: siblings.count > 1)
                        .modifier(CardReordering(
                            id: device.devicePath, title: device.volumeName, siblings: siblings, drag: volumeDrag
                        ))
                }
            }
            .padding(.leading, density == .tray ? 10 : 20)
        }
        .modifier(VolumeCardChrome(isGroup: true, density: density))
    }
}

private struct CardReordering: ViewModifier {
    @EnvironmentObject private var model: AppModel
    let id: String
    let title: String
    let siblings: [String]
    @Environment(\.isEnabled) private var isEnabled
    @ObservedObject var drag: CardDragSession

    static let handleSpace: CGFloat = 20

    func body(content: Content) -> some View {
        // 1 ↔ 2 块盘时只增减手柄，不要连保留的卡片也重建、淡入一次。
        content
            .opacity(drag.source == id ? 0.65 : 1)
            .overlay {
                if siblings.count > 1 {
                    GeometryReader { row in
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 26, height: 24)
                            .padding(.leading, 6)
                            .padding(.top, 12)
                            .overlay {
                                // NSView 手柄直接接收鼠标事件，快照只画图标，不保留拖放热区。
                                if isEnabled {
                                    CardDragHandle(id: id, rowSize: row.size, session: drag) { source, target in
                                        withAnimation(.easeInOut(duration: 0.18)) {
                                            _ = model.moveDeviceCard(source, to: target)
                                        }
                                    }
                                }
                            }
                            .accessibilityLabel(Text(verbatim: title))
                            .accessibilityAdjustableAction { direction in
                                guard isEnabled, let index = siblings.firstIndex(of: id) else { return }
                                let next = index + (direction == .increment ? 1 : -1)
                                guard siblings.indices.contains(next) else { return }
                                model.moveDeviceCard(id, to: siblings[next])
                            }
                    }
                }
            }
            .overlay {
                if drag.target == id {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                        .allowsHitTesting(false)
                }
            }
    }
}

/// 每个列表独立跟踪自己的窗口坐标，只有松开后的排序结果才由两个列表共享。
@MainActor
private final class CardDragSession: ObservableObject {
    @Published private(set) var source: String?
    @Published private(set) var target: String?
    let handles = NSHashTable<CardDragHandle.Grip>.weakObjects()

    func update(from grip: CardDragHandle.Grip, at point: NSPoint) {
        if source != grip.id { source = grip.id }
        let next = handles.allObjects.first { other in
            guard other.window === grip.window, other.id != grip.id, !other.isHiddenOrHasHiddenAncestor else {
                return false
            }
            // 手柄与卡片共用左上角原点；把卡片间距的一半也算作可落下区域。
            let row = CGRect(origin: .zero, size: other.rowSize).insetBy(dx: 0, dy: -5)
            return row.contains(other.convert(point, from: nil))
        }?.id
        if next != target { target = next }
    }

    func clear() {
        source = nil
        target = nil
    }
}

/// 使用窗口发给按下视图的连续鼠标事件，不依赖系统跨应用拖放。
private struct CardDragHandle: NSViewRepresentable {
    let id: String
    let rowSize: CGSize
    let session: CardDragSession
    let move: (String, String) -> Void

    func makeNSView(context: Context) -> Grip {
        let grip = Grip()
        session.handles.add(grip)
        return grip
    }

    func updateNSView(_ grip: Grip, context: Context) {
        grip.identifier = NSUserInterfaceItemIdentifier("device-card-grip:\(id)")
        grip.id = id
        grip.rowSize = rowSize
        grip.session = session
        grip.move = move
    }

    final class Grip: NSView {
        var id = ""
        var rowSize = CGSize.zero
        weak var session: CardDragSession?
        var move: ((String, String) -> Void)?
        private var start: NSPoint?

        override var isFlipped: Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .openHand)
        }

        override func mouseDown(with event: NSEvent) {
            start = event.locationInWindow
            NSCursor.closedHand.set()
        }

        override func mouseDragged(with event: NSEvent) {
            guard let start, let session else { return }
            let point = event.locationInWindow
            guard session.source == id || abs(point.y - start.y) >= 3 else { return }
            autoscroll(with: event)
            session.update(from: self, at: point)
        }

        override func mouseUp(with event: NSEvent) {
            start = nil
            window?.invalidateCursorRects(for: self)
            guard let session, session.source == id else { return }
            session.update(from: self, at: event.locationInWindow)
            let target = session.target
            session.clear()
            if let target { move?(id, target) }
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

private struct DeviceActivityLight: View {
    let kind: DiskActivityKind
    let name: String

    var body: some View {
        HStack(spacing: 4) {
            light(for: .generalActivity)
            light(for: .deleting)
        }
        .fixedSize()
    }

    @ViewBuilder
    private func light(for signal: DiskActivityKind) -> some View {
        let active = kind == signal
        let deleting = signal == .deleting
        let color: Color = active ? (deleting ? Palette.error : Palette.success) : .secondary
        let badge = HStack(spacing: 5) {
            ActivityPulse(enabled: active) { lit in
                Circle().frame(width: 7, height: 7)
                    .opacity(!active || lit ? 1 : 0.28)
            }
            Image(systemName: deleting ? "delete.left" : "arrow.left.arrow.right")
                .font(.caption.weight(.semibold))
                .frame(width: 14)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 7)
        .frame(height: 20)
        .background(color.opacity(0.12), in: Capsule())

        if active {
            let key = deleting ? "status.deletingVolumeCount" : "status.activeVolumeCount"
            let label = L10n.t(key, ["volumes": name])
            badge
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: label))
        } else {
            badge.accessibilityHidden(true)
        }
    }
}

struct CollapsedDiskCard: View {
    @EnvironmentObject private var model: AppModel
    let group: DeviceFleetStatus.DiskGroup
    let density: DeviceCardDensity
    let expand: () -> Void

    /// 主界面一行 4 个；托盘一行 2 个。超过 5 个不再逐个列名。
    static let namedVolumeLimit = 5

    enum VolumeListing: Equatable {
        case names([[NTFSDevice]])
        case count(Int)
    }

    static func volumeSize(_ volume: NTFSDevice) -> String {
        guard let bytes = volume.partitionBytes ?? volume.capacity?.total, bytes > 0 else { return "—" }
        return CapacityText.bytes(bytes)
    }

    static func volumesPerRow(for density: DeviceCardDensity) -> Int {
        density == .tray ? 2 : 4
    }

    static func listing(_ volumes: [NTFSDevice], density: DeviceCardDensity) -> VolumeListing {
        guard volumes.count <= namedVolumeLimit else { return .count(volumes.count) }
        let perRow = volumesPerRow(for: density)
        let rows = stride(from: 0, to: volumes.count, by: perRow).map {
            Array(volumes[$0..<min($0 + perRow, volumes.count)])
        }
        return .names(rows)
    }

    var body: some View {
        let chrome = VolumeCardChrome(isGroup: true, density: density)
        let capacity = group.ntfsCapacity
        let activity = model.activitySnapshot.kind(for: group)
        let listing = Self.listing(group.volumes, density: density)
        let action = L10n.t("devices.expandDisk", ["disk": group.disk])
        Button(action: expand) {
            VStack(alignment: .leading, spacing: 10) {
                DiskCardHeader(group: group, density: density)
                VStack(alignment: .leading, spacing: density == .tray ? 4 : 7) {
                    HStack(spacing: 6) {
                        if let capacity {
                            Text(CapacityText.summary(capacity))
                                .font(chrome.capacityFont)
                                .foregroundStyle(.secondary)
                        } else {
                            volumeListing(listing, font: chrome.detailFont)
                        }
                        Spacer(minLength: 0)
                        DeviceActivityLight(kind: activity, name: group.disk)
                    }
                    .frame(minHeight: 20)
                    if let capacity {
                        CapacityBar(capacity: capacity, activity: activity)
                        volumeListing(listing, font: chrome.detailFont)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .modifier(chrome)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text(action))
        .accessibilityLabel(Text(verbatim: ([group.disk] + group.headerBadges).joined(separator: ", ")))
    }

    /// 进度条下方对位展开卡的标识符行：副文、次要色、左对齐。
    @ViewBuilder
    private func volumeListing(_ listing: VolumeListing, font: Font) -> some View {
        Group {
            switch listing {
            case .names(let rows):
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: 6) {
                            ForEach(Array(row.enumerated()), id: \.element.id) { index, volume in
                                if index > 0 {
                                    Text(verbatim: "·")
                                }
                                HStack(spacing: 4) {
                                    Text(verbatim: volume.volumeName)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Text(verbatim: Self.volumeSize(volume))
                                        .monospacedDigit()
                                        .fixedSize()
                                }
                            }
                        }
                    }
                }
            case .count(let count):
                Text(L10n.t("devices.collapsedNtfsVolumes", [
                    "disk": group.disk, "count": String(count)
                ]))
            }
        }
        .font(font)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct VolumeCardChrome: ViewModifier {
    @Environment(\.quietDeviceChrome) private var quiet
    let isGroup: Bool
    let density: DeviceCardDensity

    private var isTrayGroup: Bool { density == .tray && isGroup }
    var titleFont: Font { isTrayGroup ? .system(size: 13, weight: .semibold) : .headline }
    var detailFont: Font { isTrayGroup ? .system(size: 11) : .caption }
    var capacityFont: Font { isTrayGroup ? detailFont.monospacedDigit() : detailFont }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        content
            .background {
                if quiet {
                    shape.fill(.regularMaterial)
                    shape.fill(Color.primary.opacity(0.07))
                } else {
                    WindowCardBackground()
                }
            }
            .overlay {
                shape.stroke(Color.primary.opacity(quiet ? 0.12 : 0.06))
            }
    }
}

private struct DiskBadge: View {
    let label: String
    let color: Color

    var body: some View {
        Text(verbatim: label)
            .font(.caption.weight(.semibold))
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.16), in: Capsule())
            .foregroundStyle(color)
    }
}

/// 主界面完整列出格式；托盘先保留盘号和容量，再根据剩余宽度收起徽章。
struct DiskFilesystemBadges: View {
    let labels: [String]
    let color: Color
    let density: DeviceCardDensity

    var body: some View {
        let more = L10n.t("devices.moreBadge")
        switch density {
        case .full:
            TrayBatchLayout {
                badges(labels)
            }
            .fixedSize(horizontal: false, vertical: true)
        case .tray:
            ViewThatFits(in: .horizontal) {
                trayRow(limit: 2, more: more)
                trayRow(limit: 1, more: more)
                trayRow(limit: 0, more: more)
            }
        }
    }

    func trayLabels(limit: Int, more: String) -> [String] {
        guard labels.count > limit else { return labels }
        return Array(labels.prefix(max(limit, 0))) + [more]
    }

    private func trayRow(limit: Int, more: String) -> some View {
        HStack(spacing: 4) {
            badges(trayLabels(limit: limit, more: more))
        }
        .fixedSize()
    }

    private func badges(_ names: [String]) -> some View {
        ForEach(names, id: \.self) { name in
            DiskBadge(label: name, color: color)
        }
    }
}

struct DeviceCard: View {
    @EnvironmentObject private var model: AppModel
    let device: NTFSDevice
    var density: DeviceCardDensity = .full
    var isChild = false
    var showsHandle = false

    private var chrome: VolumeCardChrome {
        VolumeCardChrome(isGroup: isChild, density: density)
    }

    var body: some View {
        if isChild {
            // 子卷共用整盘的背景与外框。
            volumeContent
        } else {
            volumeContent.modifier(chrome)
        }
    }

    private var volumeContent: some View {
        let activity = model.activitySnapshot.kind(for: device)
        let style = chrome
        return VStack(alignment: .leading, spacing: 10) {
            // 信息区：双击打开挂载点；按钮行不绑双击，避免误触。
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    if isChild {
                        Circle().fill(statusColor).frame(width: 7, height: 7)
                    } else {
                        Image(systemName: "externaldrive.fill")
                            .foregroundStyle(statusColor)
                    }
                    Text(device.volumeName)
                        .font(style.titleFont)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 0)
                    DiskBadge(label: statusLabel, color: statusColor)
                }
                .contentShape(Rectangle())
                .onTapGesture(count: 2, perform: openVolumeInFinder)
                .padding(.leading, showsHandle ? CardReordering.handleSpace : 0)
                VStack(alignment: .leading, spacing: density == .tray ? 4 : 7) {
                    HStack(spacing: 6) {
                        if let capacity = device.capacity {
                            Text(CapacityText.summary(capacity))
                                .font(style.capacityFont)
                                .foregroundStyle(.secondary)
                        } else {
                            volumeDetails
                        }
                        Spacer(minLength: 0)
                        DeviceActivityLight(kind: activity, name: device.volumeName)
                    }
                    // 预留信号高度，避免活动开始或结束时进度条上下跳动。
                    .frame(minHeight: 20)
                    if let capacity = device.capacity {
                        CapacityBar(capacity: capacity, activity: activity)
                        volumeDetails
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(count: 2, perform: openVolumeInFinder)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            actionRow()
        }
        .padding(14)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: accessibilityText))
    }

    private var volumeDetails: some View {
        let mountPoint = device.isMounted && !device.isUnmounted && !device.volume.isEmpty
            ? device.volume : L10n.t("devices.notMounted")
        return HStack(spacing: density == .tray ? 12 : 18) {
            labeled(L10n.t("devices.deviceLabel"), device.disk)
                .fixedSize()
            labeled(L10n.t("devices.mountPointLabel"), mountPoint)
                .lineLimit(density == .tray ? 1 : nil)
                .truncationMode(.middle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var accessibilityText: String {
        TrayDeviceRow.accessibilityLabel(device, status: statusLabel)
    }

    private func openVolumeInFinder() {
        guard let device = model.currentDevice(matching: device), device.isMounted,
              !device.isUnmounted, model.canStart(.mount, on: device),
              DiskSafety.isSafeMountPoint(device.volume) else { return }
        let url = URL(fileURLWithPath: device.volume, isDirectory: true)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        // 与侧边栏双击卷宗一致：在 Finder 中打开挂载点。
        NSWorkspace.shared.open(url)
    }

    private var statusLabel: String {
        if device.isUnmounted || !device.isMounted { return L10n.t("devices.unmounted") }
        return device.isReadWrite ? L10n.t("devices.readWrite") : L10n.t("devices.readOnly")
    }

    private var statusColor: Color {
        if device.isUnmounted || !device.isMounted { return FleetStatusDot.unmounted }
        return device.isReadWrite ? Palette.success : Palette.warning
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(title)
            Text(value).textSelection(.enabled)
        }
        .font(chrome.detailFont)
        .foregroundStyle(.secondary)
    }

    private func actionRow() -> some View {
        DeviceActionRows(tray: density == .tray) {
            if device.needsMount {
                action(.mount, "externaldrive")
                // 卷已卸载不代表整盘已经推出。允许只重试该盘，不必重新挂载或全推出。
                action(.eject, "externaldrive.badge.xmark")
            } else {
                if device.isReadOnly {
                    action(.mount, "pencil")
                }
                if device.isReadWrite {
                    action(.restore, "eye")
                }
                action(.unmount, "eject")
                action(.eject, "externaldrive.badge.xmark")
                if density == .full {
                    action(.repair, "wrench.and.screwdriver")
                    action(.rename, "character.cursor.ibeam")
                    if device.canFormat {
                        action(.format, "internaldrive")
                    }
                }
            }
        }
    }

    private func action(_ operation: DeviceAction, _ icon: String) -> some View {
        Button { [model, device] in
            guard model.canStart(operation, on: device), model.currentDevice(matching: device) != nil else { return }
            switch operation {
            case .mount, .restore, .unmount:
                model.perform(operation, on: device)
            case .rename:
                model.renameDevice = device
            case .eject where !model.settings.confirmEject:
                model.perform(operation, on: device)
            case .eject, .repair, .format:
                let confirm = WindowConfirm(deviceAction: operation, on: device, devices: model.devices) { [weak model] in
                    model?.perform(operation, on: device, confirmed: true)
                }
                if let confirm { model.presentWindowConfirm(confirm) }
            }
        } label: {
            Label(operation.localizedTitle(for: device), systemImage: icon)
        }
        .modifier(DeviceActionChrome(tray: density == .tray))
        .disabled(!model.canStart(operation, on: device))
    }
}
