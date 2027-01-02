import SwiftUI
import UniformTypeIdentifiers

private extension View {
    func packImporter(_ pack: HelpContentPack, presented: Binding<Bool>) -> some View {
        fileImporter(isPresented: presented, allowedContentTypes: [.zip]) { result in
            if case .success(let url) = result { pack.installLocal(url) }
        }
    }
}

private func packSize(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}

private let cyan = Color(red: 0.28, green: 0.93, blue: 0.96)
private let yellow = Color(red: 1, green: 0.91, blue: 0.18)

private extension Text {
    func packType(_ size: CGFloat, weight: Font.Weight = .bold,
                  tracking: CGFloat = 0.5, slant: CGFloat = 0.10) -> some View {
        font(.system(size: size, weight: weight, design: .monospaced))
            .tracking(tracking)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            // 中文回退字体不一定有斜体。以排版后的中心为轴倾斜，多行译文仍整体居中。
            .visualEffect { content, proxy in
                content.transformEffect(CGAffineTransform(a: 1, b: 0, c: -slant, d: 1,
                                                          tx: proxy.size.height * slant / 2, ty: 0))
            }
    }
}

private extension View {
    func packFrame(accent: Color = cyan) -> some View {
        let border = PackPanel(cut: 8)
        return background(.black.opacity(0.75))
            .clipShape(border)
            .overlay { border.stroke(accent.opacity(0.8), lineWidth: 1).allowsHitTesting(false) }
    }
}

private struct PackSourcePicker: View {
    @Bindable var pack: HelpContentPack

    var body: some View {
        Picker(L10n.t("dlc.source"), selection: $pack.source) {
            Text(verbatim: "GitHub").tag(UpdateDownloadSource.github)
            Text(L10n.t("dlc.proxy")).tag(UpdateDownloadSource.ghProxy)
        }
    }
}

struct HelpContentPackSources: View {
    let pack: HelpContentPack
    @State private var hovered: UpdateDownloadSource?

    var body: some View {
        let divider = cyan.opacity(0.45)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                sourceLabel.fixedSize(horizontal: true, vertical: false)
                divider.frame(width: 1)
                segments(inline: true)
            }
            VStack(spacing: 0) {
                sourceLabel
                divider.frame(height: 1)
                segments(inline: false)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .packFrame()
        .focusable()
        .onKeyPress(.leftArrow) { pack.source = .github; return .handled }
        .onKeyPress(.rightArrow) { pack.source = .ghProxy; return .handled }
        .accessibilityRepresentation { PackSourcePicker(pack: pack).pickerStyle(.segmented) }
        .disabled(pack.busy)
    }

    private var sourceLabel: some View {
        HStack(spacing: 6) {
            Text(verbatim: "//").packType(14, weight: .black).foregroundStyle(cyan).accessibilityHidden(true)
            Text(L10n.t("dlc.source")).packType(14).foregroundStyle(.white)
        }
        .padding(.horizontal, 9).padding(.vertical, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(cyan.opacity(0.13))
    }

    private func segments(inline: Bool) -> some View {
        HStack(spacing: -SegmentShape.slant) {
            segment(.github, title: L10n.t("update.direct"), inline: inline)
            segment(.ghProxy, title: L10n.t("dlc.proxy"), inline: inline)
        }
        .buttonStyle(.plain)
    }

    private func segment(_ source: UpdateDownloadSource, title: String, inline: Bool) -> some View {
        let selected = pack.source == source
        let shape = SegmentShape(first: source == .github)
        return Button { pack.source = source } label: {
            HStack(spacing: 5) {
                Image(systemName: "checkmark").font(.system(size: 12, weight: .black)).opacity(selected ? 1 : 0)
                Text(verbatim: title).packType(14, weight: .heavy, tracking: 0.2)
            }
            // 横排时先保留各自的单行宽度，再分配余量，避免长选项被等分挤换行。
            .fixedSize(horizontal: inline, vertical: true)
            .padding(.leading, shape.first ? 8 : 13)
            .padding(.trailing, shape.first ? 16 : 11)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 30, maxHeight: .infinity)
            .foregroundStyle(selected ? .black : cyan)
            .background(selected ? cyan : cyan.opacity(hovered == source ? 0.18 : 0), in: shape)
            .contentShape(shape)
        }
        .focusable(false)
        .onHover { inside in hovered = inside ? source : nil }
    }

    // 两段沿同一条斜线拼接，点击区域也按这条线划分。外侧切角由整个控件统一裁剪。
    private struct SegmentShape: Shape {
        static let slant: CGFloat = 8
        let first: Bool

        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.addLines([
                CGPoint(x: rect.minX + (first ? 0 : Self.slant), y: rect.minY),
                CGPoint(x: rect.maxX, y: rect.minY),
                CGPoint(x: rect.maxX - (first ? Self.slant : 0), y: rect.maxY),
                CGPoint(x: rect.minX, y: rect.maxY)
            ])
            path.closeSubpath()
            return path
        }
    }
}

private struct PackActionStyle: ButtonStyle {
    var secondary = false
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = PackPanel(cut: 8)
        let accent = secondary ? cyan : yellow
        let filled = !secondary || hovered || configuration.isPressed
        configuration.label
            .padding(.horizontal, 22)
            .padding(.vertical, 9)
            .frame(minWidth: 128, minHeight: 38)
            .foregroundStyle(filled ? Color.black : accent)
            .background(filled ? accent : accent.opacity(0.09), in: shape)
            .overlay { shape.stroke(accent, lineWidth: 1) }
            .shadow(color: accent.opacity(hovered ? 0.35 : 0), radius: 6)
            .opacity(configuration.isPressed ? 0.72 : 1)
            .contentShape(shape)
            .onHover { hovered = $0 }
    }
}

struct HelpContentPackCard: View {
    let pack: HelpContentPack
    @State private var picking = false
    @State private var targeted = false

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 10) {
                Text(verbatim: "// DLC  01").packType(14, weight: .black, tracking: 1)
                    .fixedSize()
                Spacer(minLength: 0)
                if let version = pack.version { Text(verbatim: "v" + version).packType(13) }
                if let bytes = pack.size { Text(verbatim: packSize(bytes)).packType(13) }
            }
            .foregroundStyle(cyan)

            if let artwork = HelpCyberpunkHeading.cardArtwork(for: L10n.t("dlc.title")) {
                Image(nsImage: artwork)
                    .renderingMode(.original).resizable().scaledToFit()
                    .frame(maxWidth: 404)
                    .accessibilityHidden(true)
            } else {
                // 源码未附带可选特别篇时，仍保留下载入口。
                Text(verbatim: "Cyberpunk 2027")
                    .font(.system(size: 36, weight: .black).italic())
                    .lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(yellow)
                    .accessibilityHidden(true)
            }
            VStack(spacing: 10) {
                Text(L10n.t("dlc.teaser")).packType(19, weight: .heavy, tracking: 1, slant: 0.19)
                    .shadow(color: cyan.opacity(0.65), radius: 0, x: 1, y: 1)
                Text(warning).packType(15, weight: .semibold)
                    .foregroundStyle(.white.opacity(0.92))
            }
            .padding(.horizontal, 8)
            Rectangle().fill(cyan.opacity(0.38)).frame(height: 1)
            VStack(spacing: 12) { actions }
                .frame(maxWidth: 440, minHeight: 116)
        }
        .padding(24)
        .multilineTextAlignment(.center)
        .foregroundStyle(.white)
        .background {
            LinearGradient(colors: [Color(red: 0.04, green: 0.15, blue: 0.19), .black, Color(white: 0.10)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                for y in stride(from: 0.0, to: size.height, by: 5) {
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.white.opacity(0.035)))
                }
            }
        }
        .clipShape(PackPanel())
        .overlay {
            PackPanel().stroke(targeted ? yellow : cyan.opacity(0.55), lineWidth: targeted ? 3 : 1)
                .allowsHitTesting(false)
        }
        .packImporter(pack, presented: $picking)
        .dropDestination(for: URL.self) { urls, _ in
            guard !pack.busy, pack.phase != .ready, urls.count == 1, let url = urls.first,
                  url.isFileURL, url.pathExtension.lowercased() == "zip" else { return false }
            pack.installLocal(url)
            return true
        } isTargeted: { hovering in
            targeted = hovering && !pack.busy && pack.phase != .ready
        }
        .environment(\.colorScheme, .dark)
    }

    private var warning: AttributedString {
        var text = AttributedString(L10n.t("dlc.warning"))
        if let rating = text.range(of: "16+") {
            text[rating].foregroundColor = yellow
            text[rating].font = .system(size: 16, weight: .black, design: .monospaced)
        }
        return text
    }

    @ViewBuilder private var actions: some View {
        HelpContentPackStatus(phase: pack.phase, source: pack.source)
        switch pack.phase {
        case .ready:
            action("dlc.read", symbol: "arrow.right", perform: pack.read)
        case .preparing, .downloading, .verifying:
            action("dlc.cancel", symbol: "xmark", secondary: true, perform: pack.cancel)
        case .installing:
            EmptyView()
        case .idle, .current, .update, .failed:
            HelpContentPackSources(pack: pack)
            if case .failed = pack.phase, !pack.lastAttemptWasLocal {
                action("dlc.retry", symbol: "arrow.clockwise") { pack.start() }
            } else {
                action("dlc.download", symbol: "arrow.down.to.line") { pack.start() }
            }
            action("dlc.local", symbol: "folder", secondary: true) { picking = true }
            Text(L10n.t("dlc.drop")).packType(13).foregroundStyle(targeted ? yellow : .white.opacity(0.85))
            Text(L10n.t("dlc.offline")).packType(14, tracking: 1)
                .padding(.horizontal, 8).foregroundStyle(cyan)
        }
    }

    private func action(_ key: String, symbol: String, secondary: Bool = false,
                        perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: 9) {
                Image(systemName: symbol).font(.system(size: 14, weight: .heavy)).accessibilityHidden(true)
                Text(L10n.t(key)).packType(16, weight: .heavy, tracking: 0.8, slant: 0.15)
            }
        }
        .buttonStyle(PackActionStyle(secondary: secondary))
    }
}

private struct PackMeter: View {
    let fraction: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState

    var body: some View {
        Group {
            if let fraction {
                GeometryReader { proxy in
                    yellow.frame(width: proxy.size.width * fraction)
                }
                .background(cyan.opacity(0.22))
            } else if reduceMotion || activeState == .inactive {
                scan(at: 0.5)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 24)) { tick in
                    scan(at: 0.5 + 0.46 * sin(tick.date.timeIntervalSinceReferenceDate * 2.4))
                }
            }
        }
        .frame(height: 10)
        .mask(Ticks())
        .accessibilityHidden(true)
    }

    // 没有可量化进度时只扫过一束亮光，不填充轨道或虚构百分比。
    private func scan(at x: CGFloat) -> some View {
        let dim = cyan.opacity(0.25)
        return LinearGradient(colors: [dim, cyan, yellow, cyan, dim],
                              startPoint: UnitPoint(x: x - 0.23, y: 0.5),
                              endPoint: UnitPoint(x: x + 0.23, y: 0.5))
    }

    private struct Ticks: Shape {
        func path(in rect: CGRect) -> Path {
            let slant = rect.height * 0.4
            let count = max(1, Int(rect.width / 11))
            let step = (rect.width - slant + 2) / CGFloat(count)
            var path = Path()
            for i in 0..<count {
                let x = rect.minX + CGFloat(i) * step
                path.addLines([CGPoint(x: x + slant, y: rect.minY),
                               CGPoint(x: x + slant + step - 2, y: rect.minY),
                               CGPoint(x: x + step - 2, y: rect.maxY),
                               CGPoint(x: x, y: rect.maxY)])
                path.closeSubpath()
            }
            return path
        }
    }
}

struct HelpContentPackStatus: View {
    let phase: HelpContentPack.Phase
    let source: UpdateDownloadSource

    var body: some View {
        switch phase {
        case .preparing: notice("dlc.preparing", symbol: "antenna.radiowaves.left.and.right")
        case .verifying: notice("dlc.verifying", symbol: "checkmark.shield")
        case .installing: notice("dlc.installing", symbol: "shippingbox")
        case let .downloading(bytes, total, rate):
            transfer(bytes: bytes, total: total, rate: rate)
        case .ready:
            notice("dlc.ready", symbol: "checkmark")
        case .failed(let key):
            notice(key, symbol: "exclamationmark.triangle.fill", accent: yellow)
        case .idle, .current, .update: EmptyView()
        }
    }

    private func notice(_ key: String, symbol: String, accent: Color = cyan) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 16, weight: .heavy)).accessibilityHidden(true)
                Text(L10n.t(key)).packType(16, weight: .heavy, tracking: 0.7, slant: 0.14)
            }
            .foregroundStyle(accent)
            switch phase {
            case .ready: PackMeter(fraction: 1)
            case .preparing, .verifying, .installing: PackMeter(fraction: nil)
            default: EmptyView()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14).padding(.vertical, 11)
        .packFrame(accent: accent)
    }

    private func transfer(bytes: Int64, total: Int64, rate: Int64) -> some View {
        let fraction = min(1, max(0, Double(bytes) / Double(max(1, total))))
        let sourceName = L10n.t(source == .github ? "update.direct" : "dlc.proxy")
        let volume = Text(verbatim: "\(packSize(bytes)) / \(packSize(total))").packType(13)
        let speed = Text(verbatim: "\(packSize(rate))/s").packType(13).foregroundStyle(cyan)
        return VStack(spacing: 9) {
            HStack(spacing: 10) {
                Text(verbatim: sourceName).packType(15, weight: .heavy)
                    .foregroundStyle(cyan).multilineTextAlignment(.leading)
                    .accessibilityLabel(L10n.t("dlc.source") + ": " + sourceName)
                Spacer(minLength: 0)
                Text(verbatim: "\(Int(fraction * 100))%")
                    .packType(18, weight: .black, slant: 0.15).fixedSize().foregroundStyle(yellow)
                    .accessibilityRepresentation { ProgressView(L10n.t("dlc.download"), value: fraction) }
            }
            PackMeter(fraction: fraction)
            ViewThatFits(in: .horizontal) {
                HStack { volume; Spacer(minLength: 10); speed }
                VStack(spacing: 4) { volume; speed }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .packFrame()
    }
}

private struct PackPanel: Shape {
    var cut: CGFloat = 18

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines([.zero, CGPoint(x: rect.width - cut, y: 0), CGPoint(x: rect.width, y: cut),
                       CGPoint(x: rect.width, y: rect.height), CGPoint(x: cut, y: rect.height),
                       CGPoint(x: 0, y: rect.height - cut)])
        path.closeSubpath()
        return path
    }
}

struct HelpContentPackMenu: View {
    let pack: HelpContentPack
    @State private var confirming = false
    @State private var picking = false

    var body: some View {
        Menu {
            if let installed = pack.installed {
                Text(verbatim: "v\(installed.version) · \(packSize(installed.size))")
            }
            switch pack.phase {
            case .failed(let message): Text(L10n.t(message))
            case .current: Text(L10n.t("dlc.current"))
            case .update(let version): Button(L10n.t("dlc.update") + " · v" + version) { pack.start() }
            case .downloading(let bytes, let total, _): Text(verbatim: "\(bytes * 100 / total)%")
            case .preparing: Text(L10n.t("dlc.preparing"))
            case .verifying: Text(L10n.t("dlc.verifying"))
            case .installing: Text(L10n.t("dlc.installing"))
            default: EmptyView()
            }
            Divider()
            if pack.busy {
                Button(L10n.t("dlc.cancel"), action: pack.cancel).disabled(pack.phase == .installing)
            } else {
                Button(L10n.t("dlc.check")) { pack.start(checkOnly: true) }
                Button(L10n.t("dlc.reinstall")) { pack.start() }
                Button(L10n.t("dlc.local")) { picking = true }
                PackSourcePicker(pack: pack).pickerStyle(.menu)
                Divider()
                Button(L10n.t("dlc.remove"), role: .destructive) { confirming = true }
            }
        } label: {
            Image(systemName: symbol).frame(width: 22, height: 24).contentShape(Rectangle())
        }
        .accessibilityLabel(L10n.t("dlc.manage"))
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .packImporter(pack, presented: $picking)
        .confirmationDialog(L10n.t("dlc.confirm"), isPresented: $confirming, titleVisibility: .visible) {
            Button(L10n.t("dlc.remove"), role: .destructive, action: pack.remove)
            Button(L10n.t("dlc.cancel"), role: .cancel) {}
        }
    }

    private var symbol: String {
        switch pack.phase {
        case .failed: return "exclamationmark.triangle"
        case .update: return "arrow.down.circle"
        case .current: return "checkmark.circle"
        default: return pack.busy ? "arrow.triangle.2.circlepath" : "ellipsis"
        }
    }
}

