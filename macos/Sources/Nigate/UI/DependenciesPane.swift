import SwiftUI
import AppKit

/// 仅中文标题较短，其他语言将操作移到标题下，避免挤压。
enum DependencyHeaderLayout: Equatable, Sendable {
    case inline
    case stacked

    static func resolve(_ language: AppLanguage) -> Self {
        switch language {
        case .system:
            return resolve(L10n.resolve(.system))
        case .zhCN, .zhTW:
            return .inline
        case .ja, .ko, .en, .de, .ru, .uk, .esMX, .ptBR, .fr:
            return .stacked
        }
    }
}

struct FSKitDependencyPresentation {
    let status: String
    let note: String

    init(_ d: DependencyStatus) {
        let defaultNote = L10n.t("dependencies.fsKit.defaultNote")
        var details: [String] = []
        if !d.isProbed {
            status = L10n.t("dependencies.detecting")
        } else if d.fsKitControlPlaneAvailable {
            status = L10n.t("dependencies.fsKit.statusReady")
        } else if !d.fsKitSupported {
            status = L10n.t("dependencies.fsKit.statusUnsupported")
        } else {
            switch d.fsKitDiagnostic {
            case .unsupportedSystem:
                status = L10n.t("dependencies.fsKit.statusUnsupported")
            case .extensionNotBundled:
                status = L10n.t("dependencies.fsKit.statusNotBundled")
                details = [L10n.t("dependencies.fsKit.notBundledNote"), L10n.t("dependencies.fsKit.buildNote")]
            case .extensionNotRegistered:
                // 没有注册记录不能证明此版本未打包扩展。
                status = L10n.t("dependencies.fsKit.statusNotDetected")
                details = [L10n.t("dependencies.fsKit.buildNote")]
            case .moduleEntitlementMissing:
                status = L10n.t("dependencies.fsKit.statusMissingEntitlement")
                details = [L10n.t("dependencies.fsKit.buildNote")]
            case .extensionDisabled:
                status = L10n.t("dependencies.fsKit.statusDisabled")
                details = [L10n.t("dependencies.fsKit.disabledNote")]
            case .moduleSignatureUnverified:
                status = L10n.t("dependencies.fsKit.statusUnavailable")
                details = [L10n.t("settings.fsKitUnverified")]
            case .controlPlaneUnavailable, nil:
                status = L10n.t("dependencies.fsKit.statusUnavailable")
            }
        }
        note = (details + [defaultNote]).joined(separator: " ")
    }

    static var onlineGuideURL: URL? {
        let path = "macos/Sources/Nigate/Resources/Help/help.\(L10n.language.rawValue).md"
        var components = URLComponents(string: "\(githubRepo)/blob/main/\(path)")
        components?.fragment = String(L10n.t("dependencies.fsKit.developerAnchor").dropFirst())
        return components?.url
    }
}

struct DependenciesPane: View {
    @EnvironmentObject private var model: AppModel
    @State private var expandedDependencies: Set<String> = []
    @Binding var isChecking: Bool
    @State private var localResult: CheckResult?

    private enum CheckResult {
        case installed, missing

        var text: String {
            L10n.t(self == .missing ? "dependencies.missingDepsDetected" : "dependencies.allInstalled")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
                .zIndex(1)
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(dependencyItems.indices, id: \.self) { index in
                        dependencyRow(index: index + 1, item: dependencyItems[index])
                    }
                }
                .padding(.horizontal, 18)
            }
            .padding(.horizontal, -18)
        }
        .padding(18)
        .overlay(alignment: .bottom) {
            if !model.settings.dynamicIslandHints, isChecking || localResult != nil {
                checkNotice
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
                    .padding(18)
                    .allowsHitTesting(false)
            }
        }
        .task(id: localResult) {
            guard localResult != nil else { return }
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            localResult = nil
        }
    }

    @ViewBuilder
    private var checkNotice: some View {
        if isChecking {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(L10n.t("dependencies.checking"))
            }
        } else if let localResult {
            let missing = localResult == .missing
            Label {
                Text(localResult.text)
            } icon: {
                Image(systemName: missing ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(missing ? Color.orange : Color.green)
            }
        }
    }

    @ViewBuilder
    private var header: some View {
        switch DependencyHeaderLayout.resolve(L10n.language) {
        case .inline:
            HStack {
                titleText
                Spacer()
                actionButtons
            }
        case .stacked:
            VStack(alignment: .leading, spacing: 10) {
                titleText
                actionButtons
            }
        }
    }

    private var titleText: some View {
        Text(L10n.t("dependencies.title")).font(.title2.weight(.semibold))
    }

    private var actionButtons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { actions }
                .controlSize(.large)
            TrayBatchLayout { actions }
                .controlSize(.regular)
                .fixedSize(horizontal: false, vertical: true)
        }
        .modifier(WindowActionChrome())
    }

    private static let checkIcon = Bundle.module.url(forResource: "list-check", withExtension: "svg", subdirectory: "Icons")
        .flatMap { NSImage(contentsOf: $0) }

    @ViewBuilder
    private var actions: some View {
        PaneActionButton(key: "dependencies.openTerminal", systemImage: "terminal") {
            model.openTerminalApp()
        }
        PaneActionButton(key: "dependencies.autoInstall", systemImage: "square.and.arrow.down") {
            model.openInstaller()
        }
        PaneActionButton(key: "dependencies.openFileSystemExtensions", systemImage: "macwindow") {
            Task { @MainActor in
                do {
                    let result = try await Shell.run("/usr/bin/open", [
                        "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.fskit.fsmodule"
                    ])
                    if !result.ok {
                        model.alert = AppAlert(
                            title: L10n.t("dialog.error"),
                            message: result.text,
                            kind: .error
                        )
                    }
                } catch {
                    model.alert = AppAlert(
                        title: L10n.t("dialog.error"),
                        message: error.localizedDescription,
                        kind: .error
                    )
                }
            }
        }
        PaneActionButton(
            key: isChecking ? "dependencies.checking" : "dependencies.checkButton",
            systemImage: "checklist",
            customImage: Self.checkIcon
        ) {
            Task { @MainActor in
                guard !model.isCheckingDependencies, !isChecking else { return }
                localResult = nil
                isChecking = true
                // 短检查也让进度提示可见，不延迟实际检测。
                let earliestFinish = ContinuousClock.now + .milliseconds(350)
                await model.refreshDependencies()
                try? await Task.sleep(until: earliestFinish, clock: .continuous)
                isChecking = false
                let result: CheckResult = dependencyItems.contains { $0.tone == .error } ? .missing : .installed
                if model.settings.dynamicIslandHints {
                    model.toast = AppToast(text: result.text, isError: result == .missing)
                } else {
                    localResult = result
                }
            }
        }
        .disabled(model.isCheckingDependencies || isChecking)
    }

    private var dependencyItems: [DependencyItem] {
        let d = model.dependencies
        let fsKit = FSKitDependencyPresentation(d)
        return [
            DependencyItem(
                id: "macos-version",
                icon: "apple.logo",
                name: macosVersionName,
                status: rowStatus(d.macosVersion, ok: L10n.t("dependencies.versionSatisfied"), missing: L10n.t("dependencies.versionUnsatisfied")),
                tone: rowTone(d.macosVersion),
                description: L10n.t("dependencies.macosVersion.description"),
                guide: L10n.t("dependencies.macosVersion.installGuide")
            ),
            DependencyItem(
                id: "swift-tools",
                icon: "hammer",
                name: L10n.t("dependencies.swift.name"),
                status: rowStatus(d.swift, ok: L10n.t("dependencies.installed"), missing: L10n.t("dependencies.missing")),
                tone: rowTone(d.swift),
                description: L10n.t("dependencies.swift.description"),
                guide: L10n.t("dependencies.swift.installGuide"),
                command: "xcode-select --install"
            ),
            DependencyItem(
                id: "homebrew",
                icon: "shippingbox",
                name: L10n.t("dependencies.brew.name"),
                status: rowStatus(d.brew, ok: L10n.t("dependencies.installed"), missing: L10n.t("dependencies.missing")),
                tone: rowTone(d.brew),
                description: L10n.t("dependencies.brew.description"),
                guide: L10n.t("dependencies.brew.installGuide"),
                command: "/bin/bash -c \"$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"",
                mirrorCommand: "/bin/zsh -c \"$(curl -fsSL https://gitee.com/cunkai/HomebrewCN/raw/master/Homebrew.sh)\""
            ),
            DependencyItem(
                id: "macfuse",
                icon: "externaldrive.connected.to.line.below",
                name: L10n.t("dependencies.macfuse.name"),
                status: rowStatus(d.macfuse, ok: L10n.t("dependencies.installed"), missing: L10n.t("dependencies.missing")),
                tone: rowTone(d.macfuse),
                description: L10n.t("dependencies.macfuse.description"),
                guide: L10n.t("dependencies.macfuse.installGuide"),
                command: "if brew list --cask macfuse >/dev/null 2>&1; then brew reinstall --cask macfuse; else brew install --cask macfuse; fi",
                instructions: [
                    .callout(
                        id: "apple-silicon-security",
                        text: L10n.t("dependencies.macfuse.appleSiliconSecurity")
                    ),
                    .paragraph(
                        id: "macos-upgrade-error",
                        text: L10n.t("dependencies.macfuse.upgradeError")
                    ),
                    .paragraph(
                        id: "macos-upgrade-security-notice",
                        text: L10n.t("dependencies.macfuse.upgradeSecurityNotice")
                    ),
                    .command(
                        id: "macos-upgrade-security-command",
                        label: L10n.t("dependencies.macfuse.upgradeSecurityLabel"),
                        command: "sudo spctl --master-disable"
                    ),
                    .paragraph(
                        id: "macos-upgrade-command-intro",
                        text: L10n.t("dependencies.macfuse.upgradeCommandIntro")
                    ),
                    .command(
                        id: "macos-upgrade-command",
                        label: L10n.t("dependencies.macfuse.upgradeCommandLabel"),
                        command: "brew upgrade --cask --greedy macfuse"
                    ),
                    .paragraph(
                        id: "macos-upgrade-approval",
                        text: L10n.t("dependencies.macfuse.upgradeApproval")
                    ),
                    .command(
                        id: "macos-upgrade-restore-security-command",
                        label: L10n.t("dependencies.macfuse.upgradeRestoreLabel"),
                        command: "sudo spctl --master-enable"
                    )
                ]
            ),
            DependencyItem(
                id: "ntfs3g",
                icon: "externaldrive.fill.badge.plus",
                name: L10n.t("dependencies.ntfs3g.name"),
                status: rowStatus(d.ntfs3g, ok: L10n.t("dependencies.installed"), missing: L10n.t("dependencies.missing")),
                tone: rowTone(d.ntfs3g),
                description: L10n.t("dependencies.ntfs3g.description"),
                guide: L10n.t("dependencies.ntfs3g.installGuide"),
                command: "brew tap gromgit/homebrew-fuse && brew install ntfs-3g-mac",
                note: L10n.t("dependencies.ntfs3g.installGuideTip")
            ),
            DependencyItem(
                id: "fswatch",
                icon: "waveform.path.ecg",
                name: L10n.t("dependencies.fswatch.name"),
                status: rowStatus(d.fswatch, ok: L10n.t("dependencies.installed"), missing: L10n.t("dependencies.missing")),
                tone: rowTone(d.fswatch),
                description: L10n.t("dependencies.fswatch.description"),
                guide: L10n.t("dependencies.fswatch.installGuide"),
                command: "brew install fswatch"
            ),
            DependencyItem(
                id: "fsKit",
                icon: "externaldrive.badge.timemachine",
                name: L10n.t("dependencies.fsKit.name"),
                status: fsKit.status,
                tone: rowTone(d.fsKitControlPlaneAvailable, isOptional: true),
                description: L10n.t("dependencies.fsKit.description"),
                guide: fsKit.note,
                isExperimental: true
            )
        ]
    }

    private var macosVersionName: String {
        let version: String
        if !model.dependencies.isProbed {
            version = L10n.t("dependencies.detecting")
        } else if model.dependencies.macosVersionString.isEmpty {
            version = L10n.t("dependencies.macosVersion.unknown")
        } else {
            version = model.dependencies.macosVersionString
        }
        return L10n.t("dependencies.macosVersion.name", ["version": version])
    }

    private func rowStatus(_ satisfied: Bool, ok: String, missing: String) -> String {
        model.dependencies.isProbed ? (satisfied ? ok : missing) : L10n.t("dependencies.detecting")
    }

    private func rowTone(_ satisfied: Bool, isOptional: Bool = false) -> DependencyRowTone {
        guard model.dependencies.isProbed else { return .checking }
        if satisfied { return .satisfied }
        return isOptional ? .optional : .error
    }

    private var fsKitDeveloperLink: some View {
        Button {
            if model.hasGuide {
                model.setTab(.help, helpAnchor: L10n.t("dependencies.fsKit.developerAnchor"))
            } else if let url = FSKitDependencyPresentation.onlineGuideURL {
                NSWorkspace.shared.open(url)
            }
        } label: {
            HStack(spacing: 4) {
                Text(L10n.t(model.hasGuide ? "dependencies.fsKit.developerGuide" : "dependencies.fsKit.developerGuideOnGitHub"))
                Image(systemName: model.hasGuide ? "arrow.right" : "arrow.up.right")
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.link)
        .font(.callout)
    }

    private func dependencyRow(index: Int, item: DependencyItem) -> some View {
        let isExpanded = expandedDependencies.contains(item.id)

        return VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    if isExpanded {
                        expandedDependencies.remove(item.id)
                    } else {
                        expandedDependencies.insert(item.id)
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    Text(String(index))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(item.statusColor)
                        .frame(width: 22, height: 22)
                        .background(item.statusColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 0 : -90))
                    Image(systemName: item.icon)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        Text(item.name)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        if item.isExperimental {
                            ExperimentalBadge()
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(item.isExperimental ? "\(item.name), \(L10n.t("settings.experimental"))" : item.name)
                    Spacer(minLength: 8)
                    statusBadge(item)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background { WindowCardBackground() }
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.primary.opacity(0.07)))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        if !item.isExperimental {
                            Text(item.name).font(.headline)
                        }
                        Text(item.description)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }

                    if let command = item.command {
                        commandCard(command, label: L10n.t("dependencies.installCommandLabel"))
                    }
                    guideCallout(item.guide, markdown: item.isExperimental)
                    if item.isExperimental {
                        fsKitDeveloperLink
                    }
                    if let mirrorCommand = item.mirrorCommand {
                        commandCard(
                            mirrorCommand,
                            label: L10n.t("dependencies.brew.installGuideMirrorCommandLabel")
                        )
                    }
                    ForEach(item.instructions) { instruction in
                        switch instruction {
                        case let .callout(_, text):
                            guideCallout(text)
                        case let .paragraph(_, text):
                            Text(text)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        case let .command(_, label, command):
                            commandCard(command, label: label)
                        }
                    }

                    if let note = item.note {
                        guideCallout(note)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Color.primary.opacity(0.07)))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
                .transition(.asymmetric(insertion: .opacity, removal: .identity))
            }
        }
    }

    private func statusBadge(_ item: DependencyItem) -> some View {
        HStack(spacing: 5) {
            switch item.tone {
            case .checking:
                ProgressView()
                    .controlSize(.small)
            case .satisfied:
                Image(systemName: "checkmark.circle.fill")
            case .optional, .error:
                Circle()
                    .fill(item.statusColor)
                    .frame(width: 7, height: 7)
            }
            Text(item.status)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(item.statusColor)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(item.statusColor.opacity(0.12), in: Capsule())
    }

    private func commandCard(_ command: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                HighlightedCodeText(source: command)
                    .frame(maxWidth: .infinity, alignment: .leading)
                CopyCommandButton(command: command)
            }
            .padding(10)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.primary.opacity(0.08)))
        }
    }

    private func guideCallout(_ text: String, markdown: Bool = false) -> some View {
        let formatted = markdown ? (try? AttributedString(markdown: text)) : nil
        return HStack(alignment: .top, spacing: 9) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Palette.accent)
                .frame(width: 3)
            Text(formatted ?? AttributedString(text))
                // 安装步骤/说明是主阅读内容，caption 过小；与描述同级 body。
                .font(.body)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
    }
}

private enum DependencyInstruction: Identifiable {
    case callout(id: String, text: String)
    case paragraph(id: String, text: String)
    case command(id: String, label: String, command: String)

    var id: String {
        switch self {
        case let .callout(id, _), let .paragraph(id, _), let .command(id, _, _):
            return id
        }
    }
}

private enum DependencyRowTone {
    case checking, satisfied, optional, error
}

private struct DependencyItem: Identifiable {
    let id: String
    let icon: String
    let name: String
    let status: String
    let tone: DependencyRowTone
    let description: String
    let guide: String
    var command: String? = nil
    var mirrorCommand: String? = nil
    var instructions: [DependencyInstruction] = []
    var note: String? = nil
    var isExperimental = false

    var statusColor: Color {
        switch tone {
        case .checking, .optional: Color.secondary
        case .satisfied: Palette.success
        case .error: Palette.error
        }
    }
}
