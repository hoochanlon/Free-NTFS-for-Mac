import SwiftUI
import AppKit
import ImageIO

@MainActor
struct WindowFieldAppearance: DynamicProperty {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var colorScheme

    var isTranslucent: Bool {
        colorScheme == .light && model.activeSkinID != nil
    }

    func background(focused: Bool, cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(Color(nsColor: .textBackgroundColor).opacity(isTranslucent ? 0.28 : 1))
            .strokeBorder(focused ? Color.accentColor : Color.primary.opacity(0.16), lineWidth: focused ? 2 : 1)
    }
}

struct SheetTextFieldChrome: ViewModifier {
    private var field = WindowFieldAppearance()
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.title3)
            .focused($focused)
            .padding(.horizontal, 8)
            .frame(minHeight: 28)
            .background {
                field.background(focused: focused, cornerRadius: 6)
                    .onTapGesture { focused = true }
            }
    }
}

struct AboutSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private static let fullAppIcon = loadAppIcon("nigate")
    private static let liteAppIcon = loadAppIcon("nigate-lite")

    private static func loadAppIcon(_ name: String) -> NSImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "svg", subdirectory: "AppIcons"),
              let image = NSImage(contentsOf: url) else { return nil }
        image.size = NSSize(width: 44, height: 44)
        return image
    }

    // swift run 保留配置文件；打包后的应用以各自的 SVG 是否存在为准。
    private static let buildFlags = NigateBuildConfig.swiftPMFlags

    private static let myNameBadge: NSImage? = {
        if let buildFlags, buildFlags["ShowMyNameBadge"] as? Bool != true { return nil }
        guard let url = Bundle.module.url(forResource: "hwuchenglung", withExtension: "svg", subdirectory: "Badges") else { return nil }
        return NSImage(contentsOf: url)
    }()

    private static let madeInBadge: (light: NSImage, dark: NSImage, label: String)? = {
        let selected = buildFlags.map { flags in
            let id = flags["MadeInBadge"] as? String
                ?? (flags["ShowMadeInTaiwanBadge"] as? Bool == true ? "taiwan-1" : "none")
            return id == "china" || id == "taiwan" ? "\(id)-1" : id
        }
        let variants = [
            (id: "china-1", resource: "madeinchina-1", label: "Made in China"),
            (id: "china-2", resource: "madeinchina-2", label: "Made in China"),
            (id: "taiwan-1", resource: "madeintaiwan-1", label: "Made in Taiwan"),
            (id: "taiwan-2", resource: "madeintaiwan-2", label: "Made in Taiwan"),
            (id: "love-1", resource: "madewithlove-1", label: "Made with Love"),
            (id: "love-2", resource: "madewithlove-2", label: "Made with Love"),
            (id: "love-3", resource: "madewithlove-3", label: "Made with Love")
        ]
        for variant in variants where selected == nil || selected == variant.id {
            guard let url = Bundle.module.url(forResource: variant.resource, withExtension: "svg", subdirectory: "Badges"),
                  let data = try? Data(contentsOf: url),
                  let light = NSImage(data: data) else { continue }

            let svg = String(decoding: data, as: UTF8.self)
            let darkSVG = switch variant.id {
            case "love-1":
                // 外圈和文字底板共用填色，提亮时同步反转镂空字的底色。
                svg.replacingOccurrences(of: "#1f1f1f", with: "#e5e5ea")
                    .replacingOccurrences(of: "#fefefe", with: "#1c1c1e")
            case "love-2", "love-3":
                // 银灰描边区分深色窗口和徽标内侧的白边。
                svg.replacingOccurrences(of: "#10100f", with: "#929297")
            default:
                svg.replacingOccurrences(of: "#292b2d", with: "#505054")
                    .replacingOccurrences(of: "#010201", with: "#505054")
                    .replacingOccurrences(of: "#ffffff", with: "#f2f2f4")
            }
            return (light, NSImage(data: Data(darkSVG.utf8)) ?? light, variant.label)
        }
        return nil
    }()

    private static let authorAvatar = loadAuthorAvatar("avatar")
    private static let easterEggAvatar = loadAuthorAvatar("hoochanlon")
    private static let githubGlyph = AboutGlyph.loadSVG("github")
    private static let blogGlyph = AboutGlyph.loadSVG("blog")
    private static let mailGlyph = AboutGlyph.loadSVG("email")
    private static let technologies = "SwiftUI · DiskArbitration · macFUSE · ntfs-3g"

    private static func loadAuthorAvatar(_ name: String) -> NSImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "svg", subdirectory: "About") else { return nil }
        let pixelSize = 176
        let options: [CFString: Any] = [
            kCGImageSourceShouldCache: true,
            kCGImageSourceThumbnailMaxPixelSize: pixelSize,
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
           let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            return NSImage(cgImage: cgImage, size: NSSize(width: 88, height: 88))
        }
        return NSImage(contentsOf: url)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAvatarHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                if let appIcon = model.hasGuide ? Self.fullAppIcon : Self.liteAppIcon {
                    Image(nsImage: appIcon)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 44, height: 44)
                        .accessibilityLabel(model.appDisplayName)
                } else {
                    Image(systemName: "bolt.horizontal.circle.fill")
                        .font(.title)
                        .foregroundStyle(Palette.accent)
                }
                VStack(alignment: .leading) {
                    Text(L10n.t("about.title")).font(.title2.weight(.semibold))
                    Text(verbatim: "\(model.appDisplayName) \(appVersion)").foregroundStyle(.secondary)
                }
            }
            Text(L10n.t("about.description"))
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    softwareInfoAndContacts
                        .frame(maxWidth: .infinity, alignment: .leading)
                    authorProfile
                }
                // 项目网址较长，单独使用整行，不受右侧签名宽度影响。
                aboutContact(
                    destination: URL(string: githubRepo)!,
                    tint: Palette.github,
                    icon: Self.githubGlyph,
                    fallback: "chevron.left.forwardslash.chevron.right",
                    label: L10n.t("about.projectLink"),
                    value: githubRepo
                )
            }
            .font(.body)
            badgeRow
            HStack(spacing: 12) {
                Button(L10n.t("about.checkUpdates")) {
                    Task { await model.checkUpdates() }
                }
                Button(L10n.t("about.visitWebsite")) {
                    if let url = URL(string: nigateWebsite) { NSWorkspace.shared.open(url) }
                }
            }
            .controlSize(.large)
            .frame(maxWidth: .infinity)
        }
        .padding(24)
        .frame(width: 560)
        .background { SheetDismissBackground() }
        .overlay(alignment: .topTrailing) {
            SheetCloseButton(image: Self.paperclip, fallback: "paperclip", dismiss: dismiss)
                .accessibilityLabel(L10n.t("about.ok"))
                .padding(8)
        }
    }

    private static let mitLicenseBadge: (light: NSImage, dark: NSImage)? = {
        if let buildFlags, buildFlags["ShowMITLicenseBadge"] as? Bool != true { return nil }
        guard let url = Bundle.module.url(forResource: "mit-license", withExtension: "svg", subdirectory: "Badges"),
              let data = try? Data(contentsOf: url),
              let light = NSImage(data: data) else { return nil }

        // MIT 官方色板：深色背景改用亮红和浅银灰，保持小字清晰。
        let darkSVG = String(decoding: data, as: UTF8.self)
            .replacingOccurrences(of: "#750014", with: "#ff1423")
            .replacingOccurrences(of: "#626a73", with: "#b8c2cc")
        return (light, NSImage(data: Data(darkSVG.utf8)) ?? light)
    }()
    private static let paperclip = AboutGlyph.loadSVG("paperclip", in: "Icons")

    @ViewBuilder
    private var badgeRow: some View {
        if Self.madeInBadge != nil || Self.mitLicenseBadge != nil {
            HStack(spacing: 12) {
                if let badge = Self.madeInBadge {
                    Image(nsImage: colorScheme == .dark ? badge.dark : badge.light)
                        .resizable()
                        .renderingMode(.original)
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 108, height: 54)
                        .accessibilityLabel(Text(verbatim: badge.label))
                }
                if let license = Self.mitLicenseBadge {
                    Image(nsImage: colorScheme == .dark ? license.dark : license.light)
                        .resizable()
                        .renderingMode(.original)
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 54, height: 54)
                        .accessibilityLabel(Text(verbatim: "MIT License"))
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var softwareInfoAndContacts: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("about.softwareInfo")).font(.headline)
                authorLine
                Text("\(L10n.t("about.version")) \(appVersion)")
                Text("\(L10n.t("about.requirement")) macOS 14+")
                technologyLine
            }
            VStack(alignment: .leading, spacing: 10) {
                aboutContact(
                    destination: URL(string: authorBlog)!,
                    tint: Palette.blog,
                    icon: Self.blogGlyph,
                    fallback: "globe",
                    label: L10n.t("about.blog"),
                    value: authorBlog
                )
                aboutContact(
                    destination: URL(string: "mailto:\(authorEmail)")!,
                    tint: Palette.mail,
                    icon: Self.mailGlyph,
                    fallback: "envelope.fill",
                    label: L10n.t("about.email"),
                    value: authorEmail
                )
            }
        }
    }

    private func avatarImage(_ image: NSImage) -> some View {
        Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fill)
            .frame(width: 88, height: 88)
    }

    private var authorProfile: some View {
        VStack(spacing: 8) {
            if let authorAvatar = Self.authorAvatar {
                let alternate = reduceMotion ? nil : Self.easterEggAvatar
                let showAlternate = isAvatarHovered && alternate != nil
                ZStack {
                    avatarImage(authorAvatar).opacity(showAlternate ? 0 : 1)
                    if let alternate {
                        avatarImage(alternate)
                            .opacity(showAlternate ? 1 : 0)
                            .blendMode(.plusLighter)
                    }
                }
                .compositingGroup()
                .rotationEffect(.degrees(showAlternate ? 360 : 0))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: isAvatarHovered)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.primary.opacity(0.08), lineWidth: 1))
                .contentShape(Circle())
                .onHover { isAvatarHovered = $0 }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("hoochanlon")
            }
            if let signature = Self.myNameBadge {
                authorSignature(signature)
            }
        }
    }

    private func authorSignature(_ image: NSImage) -> some View {
        let title = L10n.t("about.authorSignature")
        let paper = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return VStack(spacing: 3) {
            Image(nsImage: image)
                .resizable()
                .renderingMode(.template)
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 81, height: 45)
                .foregroundStyle(.primary)
            Divider()
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(minWidth: 92)
        }
        .fixedSize()
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(paper.fill(Color.primary.opacity(0.04)))
        .overlay(paper.strokeBorder(Color.primary.opacity(0.16), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(title) · 胡成龍"))
    }

    private var authorLine: some View {
        let label = L10n.t("about.author")
        return HStack(alignment: .lastTextBaseline, spacing: 0) {
            Text(verbatim: "\(label) hoochanlon(")
            annotatedCharacter("胡", reading: "Hwu")
            annotatedCharacter("成", reading: "Cheng")
            annotatedCharacter("龍", reading: "Lung")
            Text(verbatim: ")")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(label) hoochanlon (胡成龍, Hwu Cheng Lung)"))
    }

    private func annotatedCharacter(_ character: String, reading: String) -> some View {
        VStack(spacing: 0) {
            Text(verbatim: reading)
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(.secondary)
            Text(verbatim: character)
        }
        .padding(.horizontal, 1)
        .fixedSize()
    }

    /// 一行能放下就保持「标签 + 技术栈」；否则整串技术名换到下一行，避免最后一项孤行。
    private var technologyLine: some View {
        let label = L10n.t("about.technology")
        return ViewThatFits(in: .horizontal) {
            Text("\(label) \(Self.technologies)")
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                Text(Self.technologies)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label) \(Self.technologies)")
    }

    private func aboutContact(
        destination: URL,
        tint: Color,
        icon: NSImage?,
        fallback: String,
        label: String,
        value: String
    ) -> some View {
        Button {
            NSWorkspace.shared.open(destination)
        } label: {
            HStack(alignment: .center, spacing: 8) {
                AboutGlyph(image: icon, fallback: fallback)
                    .foregroundStyle(tint)
                (Text(label).foregroundStyle(.primary) + Text(value).underline().foregroundStyle(tint))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .contentShape(Rectangle())
            .linkPointer()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label)\(value)")
    }
}

/// 关于页品牌图标：优先 bundle 内 SVG（模板色跟随链接），缺失时回退 SF Symbol。
private struct AboutGlyph: View {
    let image: NSImage?
    let fallback: String

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .renderingMode(.template)
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: fallback)
                    .font(.system(size: 13))
            }
        }
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }

    static func loadSVG(_ name: String, in directory: String = "About") -> NSImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "svg", subdirectory: directory),
              let image = NSImage(contentsOf: url) else { return nil }
        image.isTemplate = true
        image.size = NSSize(width: 16, height: 16)
        return image
    }
}

struct WindowConfirm: Identifiable {
    struct Authorization {
        let path: String
        let note: String
    }

    let id = UUID()
    var title: String
    var message: String
    var authorization: Authorization? = nil
    var volumeRows: [String] = []
    var prefersWideLayout: Bool = false
    var symbol: String
    var critical: Bool
    var confirmTitle: String
    var cancellationNotice: DeviceNotice? = nil
    var deviceAction: DeviceAction? = nil
    var action: @MainActor () -> Void
}

struct DialogHeader: View {
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title3.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            if !message.isEmpty {
                Text(message)
                    .dialogMessageStyle()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct ConfirmationVolumeList: View {
    let rows: [String]
    private let visibleLimit = 5
    private let rowSpacing: CGFloat = 5

    var body: some View {
        let firstRows = VStack(alignment: .leading, spacing: rowSpacing) {
            ForEach(rows.indices.prefix(visibleLimit), id: \.self) { index in
                row(at: index)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)

        if rows.count > visibleLimit {
            // 用前五行的实际高度限定滚动区域，不依赖固定字号或行高。
            firstRows.hidden().overlay {
                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: rowSpacing) {
                        ForEach(rows.indices, id: \.self) { index in
                            row(at: index)
                        }
                    }
                    .padding(.trailing, 12)
                }
            }
        } else {
            firstRows
        }
    }

    private func row(at index: Int) -> some View {
        Text(verbatim: rows[index])
            .dialogMessageStyle()
            .lineLimit(1)
            .truncationMode(.middle)
    }
}

struct WindowConfirmCard: View {
    @EnvironmentObject private var model: AppModel
    let confirm: WindowConfirm

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            DialogHeader(title: confirm.title, message: confirm.message)
            if let authorization = confirm.authorization {
                HStack(spacing: 8) {
                    Image(systemName: confirm.symbol).foregroundStyle(.secondary)
                    Text(verbatim: authorization.path)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                Text(authorization.note)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !confirm.volumeRows.isEmpty {
                ConfirmationVolumeList(rows: confirm.volumeRows)
            }
            SheetConfirmationButtons {
                Button(L10n.t("dialog.cancel")) { model.cancelWindowConfirm() }
                    .keyboardShortcut(.cancelAction)
                Button(confirm.confirmTitle) { model.acceptWindowConfirm() }
                    .keyboardShortcut(.defaultAction)
                    .tint(confirm.critical ? Palette.error : nil)
            }
        }
        .windowConfirmChrome(width: confirm.prefersWideLayout ? 540 : 480)
    }
}

struct SheetConfirmationButtons<Buttons: View>: View {
    var spacing: CGFloat? = nil
    @ViewBuilder let buttons: Buttons

    var body: some View {
        // 在候选布局外右对齐，避免把 Spacer 旁的额外间距算进按钮所需宽度。
        ViewThatFits(in: .horizontal) {
            HStack(spacing: spacing) { buttons }
            HStack(spacing: 6) { buttons }.controlSize(.regular)
            VStack(alignment: .trailing) { buttons }
        }
        .controlSize(.large)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

struct QuitConfirmSheet: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "power.circle")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Palette.error)
                Text(L10n.t("tray.quitConfirmTitle"))
                    .font(.title2.weight(.semibold))
            }
            Text(L10n.t("tray.quitConfirmMessage"))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button(L10n.t("dialog.cancel")) { model.cancelQuit() }
                    .keyboardShortcut(.cancelAction)
                Button(L10n.t("tray.quit")) { model.confirmQuit() }
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.error)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .windowConfirmChrome()
    }
}

private extension View {
    func dialogMessageStyle() -> some View {
        font(.body)
            .foregroundStyle(.secondary)
    }

    /// 保留实底隔开遮罩下的设备文字，只在弹窗圆角内叠加当前皮肤。
    func windowConfirmChrome(width: CGFloat = 420) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return padding(24)
            .frame(width: width)
            .background {
                // 只给弹窗底板投影，避免文字和按钮在弹窗内部也投出阴影。
                shape.fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(color: .black.opacity(0.38), radius: 28, y: 12)
                    .overlay { SkinBackground(surface: .dialog).clipShape(shape) }
            }
            .overlay(shape.strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
    }
}

/// 只监听弹窗外的父窗口点击，弹窗内部的空白区域不触发关闭。
private struct SheetDismissBackground: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ParentClickMonitor(dismiss: dismiss)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// macOS 的 sheet 会阻止父窗口接收普通的 SwiftUI 点击手势。
    private struct ParentClickMonitor: NSViewRepresentable {
        let dismiss: DismissAction

        final class Coordinator {
            var monitor: Any?
        }

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeNSView(context: Context) -> NSView {
            let anchor = NSView()
            context.coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak anchor] event in
                guard let sheet = anchor?.window, let parent = sheet.sheetParent,
                      parent.attachedSheet === sheet, sheet.attachedSheet == nil,
                      let window = event.window, window === parent || window === sheet else { return event }
                let point = window.convertPoint(toScreen: event.locationInWindow)
                guard !sheet.frame.contains(point),
                      parent.contentLayoutRect.contains(parent.convertPoint(fromScreen: point)) else { return event }
                dismiss()
                return nil
            }
            return anchor
        }

        func updateNSView(_ nsView: NSView, context: Context) {}

        static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
            if let monitor = coordinator.monitor { NSEvent.removeMonitor(monitor) }
        }
    }
}

private struct SheetCloseButton: View {
    let image: NSImage?
    let fallback: String
    let dismiss: DismissAction
    @State private var isHovered = false

    var body: some View {
        Button {
            dismiss()
        } label: {
            ZStack {
                if isHovered {
                    Circle()
                        .fill(Color(.sRGB, red: 1, green: 95.0 / 255, blue: 87.0 / 255))
                        .frame(width: 12, height: 12)
                        .overlay {
                            Image(systemName: "xmark")
                                .font(.system(size: 7, weight: .bold))
                                .foregroundStyle(.black.opacity(0.65))
                        }
                } else if let image {
                    Image(nsImage: image)
                        .resizable()
                        .renderingMode(image.isTemplate ? .template : .original)
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 26, height: 26)
                        .foregroundStyle(.red)
                } else {
                    Image(systemName: fallback)
                        .font(.system(size: 22))
                        .foregroundStyle(.red)
                }
            }
            // 切换图标时保持同一个悬停和点击区域，避免指针在边缘时反复切换。
            .frame(width: 28, height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .keyboardShortcut(.cancelAction)
    }
}

struct SupportSheet: View {
    @Environment(\.dismiss) private var dismiss

    private static let pin = Bundle.module.url(forResource: "pin", withExtension: "svg", subdirectory: "Icons")
        .flatMap { NSImage(contentsOf: $0) }
    private static let telegramIcon = AboutGlyph(
        image: AboutGlyph.loadSVG("telegram", in: "Support"), fallback: "paperplane.fill"
    )
    private static let sponsorIcon = AboutGlyph(
        image: AboutGlyph.loadSVG("pay", in: "Support"), fallback: "cup.and.saucer.fill"
    )
    private static let telegramImage = loadQRCode("telegram")
    private static let sponsorImage = loadQRCode("Sponsor Code")

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(Palette.heart)
                        .accessibilityHidden(true)
                    Text(L10n.t("support.title"))
                        .font(.title2.weight(.semibold))
                }
                Text(L10n.t("support.subtitle"))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)

            HStack(alignment: .top, spacing: 28) {
                supportColumn(
                    title: L10n.t("support.telegramTitle"), icon: Self.telegramIcon, tint: .blue,
                    image: Self.telegramImage,
                    action: L10n.t("support.telegramAction"), detail: L10n.t("support.telegramDetail")
                )
                supportColumn(
                    title: L10n.t("support.sponsorTitle"), icon: Self.sponsorIcon, tint: .orange,
                    image: Self.sponsorImage,
                    action: L10n.t("support.sponsorAction"), detail: L10n.t("support.sponsorDetail")
                )
            }

            VStack(spacing: 12) {
                Divider()
                Text(L10n.t("support.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(width: 476)
        .fixedSize(horizontal: false, vertical: true)
        .background { SheetDismissBackground() }
        .overlay(alignment: .topTrailing) {
            SheetCloseButton(image: Self.pin, fallback: "pin.fill", dismiss: dismiss)
                .accessibilityLabel(L10n.t("support.ok"))
                .padding(8)
        }
    }

    private func supportColumn(
        title: String, icon: AboutGlyph, tint: Color, image: NSImage?, action: String, detail: String
    ) -> some View {
        VStack(spacing: 10) {
            Label {
                Text(title)
            } icon: {
                icon.foregroundStyle(tint)
            }
            .font(.system(size: 14, weight: .medium))

            Group {
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                } else {
                    Image(systemName: "photo.badge.exclamationmark")
                        .font(.largeTitle)
                        .foregroundStyle(.gray)
                }
            }
            .frame(width: 150, height: 150)
            .padding(6)
            .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)

            VStack(spacing: 3) {
                Text(action)
                Text(detail).foregroundStyle(.secondary)
            }
            .font(.system(size: 12))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private static func loadQRCode(_ name: String) -> NSImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Support") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }
}

extension PasswordRetention {
    private var labelKey: String {
        switch self {
        case .session: "settings.passwordSession"
        case .permanent: "settings.passwordPermanent"
        }
    }

    var title: String { L10n.t(labelKey) }
    var shortTitle: String { L10n.t(labelKey + "Short") }
    var detail: String { L10n.t(labelKey + "Desc") }
}

struct PasswordRetentionPicker: View {
    @Binding var selection: PasswordRetention

    var body: some View {
        let modes = PasswordRetention.available(isFresh: NigateProfile.current.isFresh)
        if modes.count == 1 {
            Text(selection.shortTitle)
        } else {
            let picker = Picker(L10n.t("settings.passwordRetention"), selection: $selection) {
                ForEach(modes, id: \.self) { mode in
                    Text(mode.shortTitle)
                        .accessibilityLabel(Text(mode.title))
                        .tag(mode)
                }
            }
            .labelsHidden()

            ViewThatFits(in: .horizontal) {
                picker.pickerStyle(.segmented).fixedSize()
                picker.pickerStyle(.menu).fixedSize()
            }
        }
    }
}

struct PasswordSheet: View {
    @EnvironmentObject private var model: AppModel
    let state: PasswordSheetState
    @State private var password = ""
    @State private var visible = false
    @State private var remember: Bool
    @State private var retention: PasswordRetention

    init(state: PasswordSheetState) {
        self.state = state
        _remember = State(initialValue: state.remember)
        _retention = State(initialValue: state.retention)
    }

    @ViewBuilder
    private var rememberControls: some View {
        Toggle(L10n.t("messages.passwordDialog.savePassword"), isOn: $remember)
            .toggleStyle(.checkbox)
        if remember {
            PasswordRetentionPicker(selection: $retention)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let prompt = L10n.t("messages.passwordDialog.prompt")
            DialogHeader(title: state.title, message: prompt)
            HStack {
                Group {
                    if visible {
                        TextField("", text: $password)
                    } else {
                        SecureField("", text: $password)
                    }
                }
                .accessibilityLabel(prompt)
                .modifier(SheetTextFieldChrome())
                let showTitle = L10n.t("messages.passwordDialog.showPassword")
                let hideTitle = L10n.t("messages.passwordDialog.hidePassword")
                Button {
                    visible.toggle()
                } label: {
                    // 按较宽的本地化标题预留空间，切换时不改变输入框宽度。
                    ZStack {
                        Text(showTitle).opacity(visible ? 0 : 1)
                        Text(hideTitle).opacity(visible ? 1 : 0)
                    }
                }
                .controlSize(.large)
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel(visible ? hideTitle : showTitle)
            }
            VStack(alignment: .leading, spacing: 4) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { rememberControls }
                    VStack(alignment: .leading, spacing: 4) { rememberControls }
                }
                Text(remember ? retention.detail : L10n.t("messages.passwordDialog.onlyThisTime"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .disabled(model.passwordValidationInProgress)
            HStack {
                Spacer()
                Button(L10n.t("messages.passwordDialog.cancel")) { model.cancelPassword(for: state.id) }
                    .keyboardShortcut(.cancelAction)
                    .disabled(model.passwordValidationInProgress)
                Button(L10n.t("messages.passwordDialog.confirm")) {
                    model.submitPassword(password, remember: remember, retention: retention)
                    password = ""
                    visible = false
                }
                .disabled(model.passwordValidationInProgress)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(20)
        .frame(width: 420)
    }
}
