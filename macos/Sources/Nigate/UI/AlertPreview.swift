#if DEBUG
import SwiftUI

/// `swift run nigate --preview-alerts` 只启动此场景，不进入 AppDelegate、托盘或设备扫描流程。
struct AlertPreviewApp: App {
    private let model = AppModel(settings: AlertPreviewAppearance.settings(), saveSettings: { _ in })

    var body: some Scene {
        Window("Nigate", id: "alert-preview") {
            AlertPreviewView(model: model)
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate()
                }
        }
        .defaultSize(width: 900, height: 650)
        .windowResizability(.contentMinSize)
    }
}

/// 只读取外观。首次展示和重新同步使用同一规则，不覆盖预览语言或其他偏好。
@MainActor
enum AlertPreviewAppearance {
    static func settings(from url: URL = NigateProfile.current.settingsURL,
                         basedOn current: AppSettings = AppSettings()) -> AppSettings {
        let saved = SettingsStore.load(from: url)
        var preview = current
        preview.themeIsLight = saved.themeIsLight
        preview.skinID = saved.skinID
        return preview
    }

    static func follow(_ enabled: Bool, in model: AppModel, from url: URL = NigateProfile.current.settingsURL) async {
        // 停止监听时保留最后一帧的外观，作为独立预览的起点。
        guard enabled, !Task.isCancelled else { return }

        func refresh() {
            let next = settings(from: url, basedOn: model.settings)
            guard next.themeIsLight != model.settings.themeIsLight || next.skinID != model.settings.skinID else { return }
            model.settings = next
        }

        // SettingsStore 会原子替换 settings.json，监听目录才能连续收到多次换肤。
        let fd = Darwin.open(url.deletingLastPathComponent().path, O_EVTONLY | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else {
            // 正式应用可能还没创建配置目录，切回预览时再读取。
            refresh()
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification) {
                guard !Task.isCancelled else { return }
                refresh()
            }
            return
        }
        let (updates, events) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { events.yield(()) }
        source.setCancelHandler { Darwin.close(fd) }
        source.resume()
        defer { source.cancel() }
        refresh()
        for await _ in updates {
            guard !Task.isCancelled else { return }
            refresh()
        }
    }
}

private func previewVolume(_ disk: String = "disk4s1", name: String = "Samsung USB") -> NTFSDevice {
    NTFSDevice(
        disk: disk, devicePath: "/mock/\(disk)", volume: "/mock/\(name)",
        volumeName: name, volumeUuid: nil, isReadOnly: true, options: "read-only",
        isMounted: true, isUnmounted: false, canFormat: false, capacity: nil
    )
}

enum AlertPreviewScenario: String, CaseIterable {
    case mountTimeout = "messages.mountTimeout.title"
    case timeout = "messages.operationTimeout"
    case unclean = "messages.mountError"
    case busy = "messages.unmountError"
    case denied = "messages.ejectError"
    case restore = "messages.restoreError"
    case repair = "devices.repair"
    case rename = "devices.rename"
    case format = "devices.format"
    case batch = "devices.mountAll"
    case macFUSE, ntfs3g = "ntfs-3g", fsKit = "FSKit"
    case installer = "dependencies.autoInstall"
    case authorization = "settings.authorization.title"
    case keychain = "settings.passwordRetention"
    case commandLine = "settings.commandLineTool.title"
    case aliasRepairFailed = "settings.commandLineTool.aliasRepairFailed"

    var title: String {
        switch self {
        case .macFUSE, .ntfs3g, .fsKit: rawValue
        default: L10n.t(rawValue)
        }
    }

    @MainActor
    func alert(using model: AppModel) -> AppAlert {
        // 只给正式错误映射提供样例，不把模拟卷加入设备列表或自动挂载队列。
        func device(_ error: AppError, _ action: DeviceAction = .mount) -> AppAlert {
            model.deviceErrorAlert(error, on: previewVolume(), action: action)
        }

        switch self {
        case .mountTimeout: return device(.mountTimeout(seconds: Int(MountService.ntfs3gMountTimeout)))
        case .timeout: return device(.timeout(""), .unmount)
        case .unclean: return device(.uncleanVolume)
        case .busy: return device(.failed("Resource busy"), .unmount)
        case .denied: return device(.unmountNotPermitted, .eject)
        case .restore: return device(.userMessage(L10n.t("errors.readOnly")), .restore)
        case .repair: return device(.coded("REPAIR_INVALID_PATH"), .repair)
        case .rename: return device(.coded("RENAME_LABEL_FAILED: Resource busy"), .rename)
        case .format: return device(.coded("FORMAT_REMOUNT_FAILED"), .format)
        case .macFUSE: return device(.macfuseMissing)
        case .ntfs3g: return device(.ntfs3gMissing)
        case .fsKit: return device(.fsKitUnavailable)
        case .batch: return AppAlert(title: title, message: L10n.t("devices.batchConfirm.changed"), kind: .warning)
        case .installer: return AppAlert(title: title, message: L10n.t("errors.installer"), kind: .error)
        case .authorization:
            return AppAlert(title: title, message: L10n.t("settings.authorization.unsupported"), kind: .error)
        case .keychain:
            return AppAlert(title: title, message: L10n.t("settings.passwordKeychainError"), kind: .error)
        case .commandLine: return .aliasRepaired
        case .aliasRepairFailed: return .aliasRepairFailed
        }
    }
}

enum IslandPreviewScenario: String, CaseIterable {
    case mount, restore, unmount, eject, repair, format, cancelled, disconnected
    case longSingleLine, longMultiline
    case partitions, duplicates, batchMount, batchRestore, batchUnmount, batchEject, automatic, multitask, many
    case batch = "success", partial, batchFailed = "failure", batchCancelled = "cancel", mixed, sequence
    case refreshFailed, missingDependencies, updateFailed, invalidRelease
    case skinLoadFailed, skinImportFailed, skinRemoveFailed, skinRemoveSomeFailed

    struct Sample {
        let title: String
        let progress: IslandNoticeQueue.Message?
        let result: IslandNoticeQueue.Message
        var intermediate: [IslandNoticeQueue.Message] = []
        var stages: [IslandNoticeQueue.Message] { [progress].compactMap { $0 } + intermediate + [result] }

        // 错误场景直接停在结果，播放动画时仍从操作开始处演示。
        var initial: IslandNoticeQueue.Message { result.isError ? result : (progress ?? result) }
    }

    static let grouped: [Self] = [
        .partitions, .duplicates, .batchMount, .batchRestore, .batchUnmount, .batchEject, .automatic,
        .multitask, .many, .batch, .partial, .batchFailed, .batchCancelled, .mixed, .sequence
    ]

    private static func partitions(_ names: [String]) -> [NTFSDevice] {
        names.enumerated().map { previewVolume("disk4s\($0.offset + 2)", name: $0.element) }
    }

    private static var fleet: [NTFSDevice] {
        ["Samsung T9", "SanDisk", "Studio Backup", "Kingston", "Photos", "Archive"].enumerated().map {
            previewVolume("disk\($0.offset + 4)s1", name: $0.element)
        }
    }

    private var taskSample: Sample {
        let devices = Self.fleet
        let actions: [DeviceAction] = [.mount, .mount, .repair, .unmount, .unmount]
        let tasks = zip(actions, devices).map { DeviceNotice($0, on: $1, devices: devices) }
        let progress = DeviceNotice.taskSummary(tasks.map { $0.key(.progress) }, completed: false)
        var intermediate: [IslandNoticeQueue.Message] = []
        // 用独立队列演示连续成功的合并，不向 AppModel 发送事件。
        var queue = IslandNoticeQueue()
        let start = ContinuousClock.now
        for (index, task) in tasks.enumerated() {
            let success = DeviceActionSuccess(key: "messages.\(task.action.rawValue)Success")
            queue.enqueueDeviceResult(task.success(success, on: devices[index]), at: start + .milliseconds(index * 120))
            if self == .sequence, index == 0 || index == 2, let current = queue.current {
                intermediate.append(current)
            }
        }
        return Sample(title: L10n.t("island.\(rawValue)"), progress: .deviceResult(progress),
                      result: queue.current!, intermediate: intermediate)
    }

    var sample: Sample {
        // 同盘同名卷会带上父盘和分区号，使用真实的消歧规则生成单行长提示。
        let volume = self == .longSingleLine ? previewVolume(name: "Samsung T9 Studio Archive 2026") : previewVolume()
        let devices = self == .longSingleLine ? [volume, previewVolume("disk4s2", name: volume.volumeName)] : [volume]
        func single(_ action: DeviceAction, _ kind: BottomProgress.Kind, previewTitle: String? = nil) -> Sample {
            let notice = DeviceNotice(action, on: volume, devices: devices)
            let result = self == .cancelled ? notice.cancellation
                : notice.success(DeviceActionSuccess(key: "messages.\(action.rawValue)Success"), on: volume)
            let progress = BottomProgress.islandText(kind, t: L10n.t).map {
                IslandNoticeQueue.Message(text: $0, isProgress: true, deviceKey: notice.key(.progress))
            }
            let title = self == .cancelled ? L10n.t("messages.cancelled", ["action": notice.title]) : notice.title
            return Sample(title: previewTitle ?? title, progress: progress, result: .deviceResult(result))
        }

        func batch(_ targets: [NTFSDevice], action: DeviceAction = .mount, titleKey: String = "devices.mountAll",
                   previewTitle: String? = nil) -> Sample {
            let notice = DeviceNotice(batch: action, title: L10n.t(titleKey), targets: targets)
            var batch = AppModel.BatchNotice(id: UUID(), notice: notice)
            let progress = IslandNoticeQueue.Message.deviceResult(batch.progress)
            var intermediate: [IslandNoticeQueue.Message] = []
            let step = max(1, targets.count / 3)
            for (index, target) in targets.enumerated() {
                let outcome: AppModel.DeviceActionOutcome = switch self {
                case .batchCancelled: .cancelled
                case .batchFailed: .failed
                case .partial where index == 2: .failed
                case .mixed where index == 1: .failed
                case .mixed where index == 3: .cancelled
                case .mixed where index == 4: .skipped
                default: .succeeded
                }
                batch.outcomes[target.identity] = outcome
                if self != .batchCancelled, index + 1 < targets.count, (index + 1).isMultiple(of: step) {
                    intermediate.append(.deviceResult(batch.progress))
                }
            }
            return Sample(title: previewTitle ?? L10n.t("island.\(rawValue)"), progress: progress,
                          result: .deviceResult(batch.result), intermediate: intermediate)
        }

        func errorToast(_ key: String, _ params: [String: String] = [:], progress: IslandNoticeQueue.Message? = nil) -> Sample {
            let toast = AppToast(text: L10n.t(key, params), isError: true)
            return Sample(title: toast.text, progress: progress, result: .toast(toast))
        }

        let names = [volume.noticeName(in: devices)]
        switch self {
        case .mount, .cancelled: return single(.mount, .remountReadWrite(names: names))
        case .restore: return single(.restore, .restoreReadOnly(names: names))
        case .unmount: return single(.unmount, .unmount(names: names))
        case .eject: return single(.eject, .eject(names: names))
        case .repair: return single(.repair, .repair(names: names))
        case .format: return single(.format, .format(names: names))
        case .disconnected:
            // 固定的非空样例只有断开结果，没有执行阶段。
            let result = DeviceNotice.disconnected([volume], in: [volume])!
            return Sample(title: result.text, progress: nil, result: .deviceResult(result))
        case .longSingleLine:
            return single(.unmount, .unmount(names: names), previewTitle: L10n.t("dialog.previewLongSingleLine"))
        case .longMultiline:
            let volumes = ["Studio Camera Originals", "Project Footage 2026", "Final Exports and Backups"]
            return batch(Self.partitions(volumes), previewTitle: L10n.t("dialog.previewLongMultiline"))
        case .partitions: return batch(Self.partitions(["Studio", "Exports", "Archive"]))
        case .duplicates: return batch(Self.partitions(["Untitled", "Untitled", "Backup"]))
        case .automatic: return batch(Self.partitions(["Photos", "Videos", "Music", "Backup"]))
        case .batchMount: return batch(Self.fleet)
        case .batchRestore: return batch(Self.fleet, action: .restore, titleKey: "devices.restoreAllReadOnly")
        case .batchUnmount: return batch(Self.fleet, action: .unmount, titleKey: "devices.unmountAll")
        case .batchEject: return batch(Self.fleet, action: .eject, titleKey: "devices.ejectAll")
        case .many:
            return batch((1...24).map { previewVolume("disk\($0 + 3)s1", name: "External Studio Archive \($0)") })
        case .batch, .batchCancelled, .batchFailed: return batch(Array(Self.fleet.prefix(2)))
        case .partial, .mixed: return batch(Self.fleet)
        case .multitask, .sequence: return taskSample
        case .refreshFailed: return errorToast("messages.refreshFailed", ["error": "mount / diskutil list"])
        case .missingDependencies:
            return errorToast("dependencies.missingDepsDetected",
                              progress: .init(text: L10n.t("dependencies.checking"), isProgress: true))
        case .updateFailed, .invalidRelease:
            // 检查更新的开始提示也是一条普通消息，不显示进度转圈。
            let start = AppToast(text: L10n.t("about.checkingUpdates"))
            return errorToast(self == .updateFailed ? "about.checkFailed" : "about.invalidRelease",
                              progress: .toast(start))
        case .skinLoadFailed: return errorToast("skin.loadFailed")
        case .skinImportFailed: return errorToast("skin.importFailed")
        case .skinRemoveFailed: return errorToast("skin.removeFailed")
        case .skinRemoveSomeFailed: return errorToast("skin.removeSomeFailed")
        }
    }
}

private struct IslandPreview: View {
    let sample: IslandPreviewScenario.Sample
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var message: IslandNoticeQueue.Message?
    @State private var playback: UUID?

    var body: some View {
        // 上下两区平分剩余高度，标题换行或通知收起时都不移动预览中心。
        VStack(spacing: 0) {
            Text(sample.title)
                .font(.system(size: 17, weight: .semibold))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .frame(minHeight: 0, maxHeight: .infinity, alignment: .bottom)

            RootView.noticeView(message, reduceMotion: reduceMotion)
                .fixedSize(horizontal: false, vertical: true)
                .frame(height: RootView.NoticeLayout.minHeight)

            HStack(spacing: 10) {
                if let progress = sample.progress {
                    Button(L10n.t("dialog.previewProgress")) { show(progress) }
                }
                Button(L10n.t("dialog.previewResult")) { show(sample.result) }
                Button(L10n.t("dialog.previewPlay"), systemImage: "play.fill") { playback = UUID() }
                    .buttonStyle(.borderedProminent)
            }
            .controlSize(.large)
            .padding(.top, 32)
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .offset(y: -32)
        .onAppear { show(sample.initial) }
        .task(id: playback) {
            guard playback != nil else { return }
            // 允许停在任意阶段细看。重播时沿用正式消息的停留时长及收放动画。
            message = nil
            do {
                if !reduceMotion { try await Task.sleep(for: .milliseconds(350)) }
                for stage in sample.stages {
                    message = stage
                    // 同批次的计数是原位更新，只有最终结果需单独计入完整阅读时间。
                    let updating = !sample.intermediate.isEmpty && stage != sample.result
                    try await Task.sleep(for: updating ? .milliseconds(1100) : stage.minimumDuration)
                }
                message = nil
            } catch { return }
        }
    }

    private func show(_ stage: IslandNoticeQueue.Message) {
        playback = nil
        message = stage
    }
}

/// 只选择已有素材，不提供导入、删除或保存正式设置的入口。
private struct PreviewSkinPicker: View {
    @ObservedObject var model: AppModel
    let dismiss: () -> Void
    @Environment(\.controlActiveState) private var activeState
    @State private var custom: [String] = []

    var body: some View {
        ViewThatFits(in: .vertical) {
            content.fixedSize(horizontal: false, vertical: true)
            ScrollView { content }
        }
        .frame(width: 336)
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(.regularMaterial)
                .shadow(color: .black.opacity(0.25), radius: 12, y: 4)
        }
        .onChange(of: activeState) {
            if activeState != .key { dismiss() }
        }
        .task {
            guard let ids = try? await SkinImageStore.shared.customIDs(createDirectory: false),
                  !Task.isCancelled else { return }
            custom = SettingsStore.load().orderedCustomSkinIDs(ids)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.t("skin.builtIn")).font(.headline)
                Spacer()
                Button(L10n.t("skin.restore")) { select(nil) }
                    .disabled(model.settings.skinID == nil)
            }
            thumbnails(SkinImageStore.builtIns)
            if !custom.isEmpty {
                Text(L10n.t("skin.custom")).font(.headline)
                thumbnails(custom)
            }
        }
    }

    private func thumbnails(_ ids: [String]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                let artwork = model.skinArtworkID(for: id)
                let selected = model.settings.skinID == id
                let name = SkinImageStore.builtIns.contains(id) ? artwork : "\(L10n.t("skin.custom")) \(index + 1)"
                Button { select(id) } label: {
                    SkinPreview(id: artwork, store: .shared, previewID: .constant(nil))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(alignment: .bottomLeading) {
                            if SkinImageStore.isVideo(artwork) {
                                Image(systemName: "play.circle.fill").foregroundStyle(.white, .black.opacity(0.55)).padding(5)
                            }
                        }
                        .overlay(alignment: .topTrailing) {
                            if selected {
                                RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.accent, lineWidth: 2)
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.white, Palette.accent).padding(5)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: name))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private func select(_ id: String?) {
        model.settings.skinID = id
        dismiss()
    }
}

private struct AlertPreviewView: View {
    private enum Surface { case window, tray, island }

    @ObservedObject var model: AppModel
    @State private var scenario = AlertPreviewScenario.mountTimeout
    @State private var islandScenario = IslandPreviewScenario.mount
    @State private var surface = Surface.window
    @State private var language = AppLanguage.system
    @State private var syncAppearance = true
    @State private var choosingSkin = false

    private static let controlsHeight: CGFloat = 54
    private static let controlsInset: CGFloat = 20
    private static let syncIcon = Image.nigateIcon("sync", fallback: "arrow.triangle.2.circlepath")

    private var appearanceControls: some View {
        HStack(spacing: 8) {
            if !syncAppearance {
                Button {
                    choosingSkin = true
                } label: {
                    Label(L10n.t("skin.title"), systemImage: "photo.on.rectangle")
                }
                let light = model.settings.themeIsLight
                let title = L10n.t(light ? "theme.toggleDark" : "theme.toggleLight")
                Button {
                    model.settings.themeIsLight.toggle()
                } label: {
                    Label(title, systemImage: light ? "moon.fill" : "sun.max.fill")
                }
            }
            Toggle(isOn: $syncAppearance) {
                Label {
                    Text(L10n.t("dialog.previewSyncAppearance"))
                } icon: {
                    Self.syncIcon.resizable().scaledToFit().frame(width: 18, height: 18)
                }
            }
            .toggleStyle(.button)
            .tint(Palette.accent)
            .accessibilityHint(Text(verbatim: syncAppearance ? L10n.t("dialog.previewStopSync") : ""))
        }
        .labelStyle(.iconOnly)
        .fixedSize()
    }

    private var islandSidebar: some View {
        let grouped = IslandPreviewScenario.grouped
        let items = IslandPreviewScenario.allCases.filter { !grouped.contains($0) }.map { (scenario: $0, sample: $0.sample) }
        return List(selection: Binding<IslandPreviewScenario?>(get: { islandScenario }, set: {
            if let choice = $0 { islandScenario = choice }
        })) {
            Section(L10n.t("tabs.devices")) {
                ForEach(items.filter { !$0.sample.result.isError }, id: \.scenario) { item in
                    Text(item.sample.title).lineLimit(2).tag(item.scenario)
                }
            }
            Section(L10n.t("island.section")) {
                ForEach(grouped, id: \.self) { scenario in
                    Text(L10n.t("island.\(scenario.rawValue)")).lineLimit(2).tag(scenario)
                }
            }
            Section(L10n.t("dialog.error")) {
                ForEach(items.filter { $0.sample.result.isError }, id: \.scenario) { item in
                    Text(item.sample.title).lineLimit(2).tag(item.scenario)
                }
            }
        }
        .listStyle(.sidebar)
    }

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if surface == .island {
                    islandSidebar
                } else {
                    sidebar
                }
            }
            .frame(width: 240)
            Divider()
            VStack(spacing: 0) {
                controls
                Divider()
                preview
            }
        }
        .disabled(choosingSkin)
        .accessibilityHidden(choosingSkin)
        .overlay {
            if choosingSkin {
                // 系统 popover 只避让屏幕边缘，这里让面板始终对齐窗口内的工具栏。
                ZStack(alignment: .topTrailing) {
                    Button { choosingSkin = false } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel(L10n.t("dialog.cancel"))

                    PreviewSkinPicker(model: model) { choosingSkin = false }
                        .padding(.top, Self.controlsHeight + 8)
                        .padding(.trailing, Self.controlsInset)
                        .padding(.bottom, 16)
                }
            }
        }
        .navigationTitle("Nigate · \(L10n.t(surface == .island ? "settings.dynamicIslandHints" : "dialog.previewTitle"))")
        .environmentObject(model)
        .preferredColorScheme(model.settings.themeIsLight ? .light : .dark)
        .task(id: syncAppearance) {
            await AlertPreviewAppearance.follow(syncAppearance, in: model)
        }
        .onAppear(perform: showAlert)
        .onChange(of: surface) { showAlert() }
    }

    private var sidebar: some View {
        List(selection: Binding<AlertPreviewScenario?>(get: { scenario }, set: { choice in
            guard let choice else { return }
            scenario = choice
            showAlert()
        })) {
            Section(L10n.t("tabs.devices")) {
                rows([.mountTimeout, .timeout, .unclean, .busy, .denied, .restore, .repair, .rename, .format, .batch])
            }
            Section(L10n.t("tabs.dependencies")) {
                rows([.macFUSE, .ntfs3g, .fsKit, .installer])
            }
            Section(L10n.t("tabs.settings")) {
                rows([.authorization, .keychain, .commandLine, .aliasRepairFailed])
            }
        }
        .listStyle(.sidebar)
    }

    private func rows(_ scenarios: [AlertPreviewScenario]) -> some View {
        ForEach(scenarios, id: \.self) { item in
            Text(item.title).lineLimit(2).tag(item)
        }
    }

    private var surfacePicker: some View {
        Picker(L10n.t("dialog.previewTitle"), selection: $surface) {
            Text(L10n.t("menu.window")).tag(Surface.window)
            Text(L10n.t("dialog.previewTray")).tag(Surface.tray)
            Text(L10n.t("dialog.previewIsland")).tag(Surface.island)
        }
        .labelsHidden()
    }

    private var controls: some View {
        HStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                surfacePicker.pickerStyle(.segmented).fixedSize()
                surfacePicker.pickerStyle(.menu)
            }
            Spacer(minLength: 0)
            LanguagePicker(selection: Binding(get: { language }, set: { choice in
                L10n.apply(choice)
                language = choice
                showAlert()
            })).fixedSize()
            appearanceControls
        }
        .padding(.horizontal, Self.controlsInset)
        .frame(height: Self.controlsHeight)
    }

    private var preview: some View {
        ZStack {
            if surface == .tray {
                Color(nsColor: .windowBackgroundColor)
                if let alert = model.alert {
                    AppAlertCard(alert: alert).inTray
                        .fixedSize(horizontal: true, vertical: true)
                        .background { SkinBackground(surface: .tray) }
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: TrayLayout.cornerRadius, style: .continuous))
                        .shadow(color: .black.opacity(0.2), radius: 16, y: 6)
                }
            } else {
                ZStack {
                    SkinBackground()
                    if surface == .island {
                        IslandPreview(sample: islandScenario.sample)
                            .id(islandScenario)
                            .id(language)
                    } else if let alert = model.alert {
                        Color.black.opacity(0.46)
                        AppAlertCard(alert: alert).inWindow
                    }
                }
                .modifier(SkinImageProvider(clearsInvalidSelection: false))
            }
            if surface != .island, model.alert == nil {
                Button(L10n.t("dialog.previewAgain"), systemImage: "arrow.clockwise", action: showAlert)
                    .controlSize(.large)
            }
        }
        .frame(minWidth: TrayLayout.alphabeticWidth + 64, minHeight: 550)
        .clipped()
    }

    private func showAlert() {
        model.alert = surface == .island ? nil : scenario.alert(using: model)
    }
}
#endif
