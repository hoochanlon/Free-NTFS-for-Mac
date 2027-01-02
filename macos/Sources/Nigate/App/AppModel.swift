import Combine
import Foundation
import NigateFSKitCore

enum AppQuitPhase: Equatable {
    case idle
    case confirming
    case exiting
}

@MainActor
final class AppModel: ObservableObject {
    // MARK: - 界面共享状态

    @Published var settings: AppSettings {
        didSet {
            // 即使 SwiftUI 把 A → B → A 合并成一次刷新，也要让最后一次选择启动新任务。
            if oldValue.skinID != settings.skinID { skinRevision &+= 1 }
        }
    }
    private(set) var skinRevision: UInt64 = 0

    func retrySkinLoad() {
        objectWillChange.send()
        skinRevision &+= 1
    }
    @Published var devices: [NTFSDevice] = [] {
        didSet {
            rebuildDeviceCards()
            // 展开、折叠时整盘都在顶层，直接沿用卡片的分组结果。
            sharedParentDisks = Set(deviceCards.compactMap { card -> String? in
                guard case .disk(let group) = card else { return nil }
                return group.disk
            })
            collapsedDisks.formIntersection(sharedParentDisks)
        }
    }
    private(set) var sharedParentDisks: Set<String> = []
    private var collapsedDisks: Set<String> = []
    private(set) var deviceCards: [DeviceFleetStatus.Card] = []
    var cardPresentation = DeviceCardPresentation()
    private(set) var mainCardRevision: UInt64 = 0

    private func rebuildDeviceCards() {
        let ordered = DeviceFleetStatus.CardOrder.apply(settings.deviceCardOrder ?? [], to: devices)
        deviceCards = DeviceFleetStatus.cards(in: ordered, collapsed: collapsedDisks)
        updateCardPresentation()
    }

    func updateCardPresentation(removal: DeviceCardPresentation.Motion? = nil) {
        let revision = cardPresentation.revision
        cardPresentation.update(deviceCards, removal: removal)
        if cardPresentation.revision != revision, quitPhase == .idle {
            // 事件发生时不可见，就不要在重新打开窗口或切回设备页时补播。
            if tab == .devices, isMainWindowVisible { mainCardRevision = cardPresentation.revision }
            TrayController.shared.fadeDeviceChange(in: self)
        }
    }

    @discardableResult
    func moveDeviceCard(_ source: String, to target: String) -> Bool {
        guard let order = DeviceFleetStatus.CardOrder.moving(
            source, to: target, in: deviceCards, keeping: settings.deviceCardOrder ?? []
        ) else { return false }
        settings.deviceCardOrder = order
        rebuildDeviceCards()
        persist()
        return true
    }

    func toggleDisk(_ disk: String) {
        guard sharedParentDisks.contains(disk) else { return }
        objectWillChange.send()
        if !collapsedDisks.insert(disk).inserted { collapsedDisks.remove(disk) }
        rebuildDeviceCards()
        TrayController.shared.updateResizeAvailability()
    }

    @Published var dependencies = DependencyStatus()
    @Published private(set) var isCheckingDependencies = false
    let hasGuide: Bool
    // 与主窗口和托盘共用生命周期；Lite 不创建手册播放器。
    let guidePack: HelpContentPack?
    @Published private(set) var guideAudio: HelpGuideAudio?
    let guideReading: HelpReadingHistory
    // Lite 只隐藏换肤入口，不改变两版共用的背景选择。
    var hasSkins: Bool { hasGuide || settings.liteSkinsUnlocked }
    var canUnlockLiteSkins: Bool {
        !hasSkins && tab == .devices && quitPhase == .idle && !hasPresentedDialog &&
            deviceListAppearance == .empty && cardPresentation.cards.isEmpty && progressHint == nil
    }

    func unlockLiteSkins() {
        guard canUnlockLiteSkins else { return }
        settings.liteSkinsUnlocked = true
        persist()
    }

    // 两版共用同一个设置 ID，只在展示和加载时选择对应版本的素材。
    func skinArtworkID(for id: String) -> String {
        SkinImageStore.artworkID(for: id, lite: !hasGuide)
    }
    var activeSkinID: String? { settings.skinID.map(skinArtworkID(for:)) }
    var appDisplayName: String { hasGuide ? "Nigate" : "Nigate Lite" }
    @Published private(set) var tab: AppTab = .dependencies

    var pendingHelpAnchor: String?

    func setTab(_ next: AppTab, helpAnchor: String? = nil) {
        guard next != .help || hasGuide, next != .skins || hasSkins else { return }
        pendingHelpAnchor = next == .help ? helpAnchor : nil
        tab = next
    }
    @Published var statusText = ""
    @Published var protectLocked: Bool {
        didSet {
            // 无论从设置还是盾牌解锁，都不再自动恢复保护。
            if !protectLocked { restoreStatusLock = false }
        }
    }
    @Published var busyDisks: Set<String> = []
    // 两个界面共用。点击时同步预留整批目标，实际执行和进度仍逐卷记录。
    @Published var deviceReservations: [UUID: Set<String>] = [:]
    @Published var passwordSheet: PasswordSheetState? {
        didSet { if passwordSheet == nil { resumeAutoMountAfterDialog() } }
    }
    let mountAuthorization = MountAuthorization()
    let passwordStore: AdminPassword
    @Published private(set) var permanentPasswordPresent = false
    @Published private(set) var passwordStorageBusy = false
    private var passwordGeneration = 0
    var hasRememberedPassword: Bool {
        settings.passwordRetention == .permanent ? permanentPasswordPresent : PasswordMemory.hasPassword
    }
    @Published private(set) var passwordValidationInProgress = false
    @Published var alert: AppAlert? {
        didSet { if alert == nil { resumeAutoMountAfterDialog() } }
    }

    func dismissAlert(_ id: AppAlert.ID) {
        // 旧卡片退场时，同批次的下一条提示可能已到达。
        guard alert?.id == id else { return }
        alert = nil
    }

    @Published var aboutOpen = false {
        didSet { if !aboutOpen { resumeAutoMountAfterDialog() } }
    }
    @Published var supportOpen = false {
        didSet { if !supportOpen { resumeAutoMountAfterDialog() } }
    }
    @Published var quitConfirmOpen = false
    /// 操作确认和退出确认使用主窗口内的自绘遮罩。
    @Published var windowConfirm: WindowConfirm? {
        didSet {
            updateOperationRing()
            if windowConfirm == nil { resumeAutoMountAfterDialog() }
        }
    }
    @Published var renameDevice: NTFSDevice? {
        didSet {
            updateOperationRing()
            if renameDevice == nil { resumeAutoMountAfterDialog() }
        }
    }

    var hasPresentedDialog: Bool {
        quitConfirmOpen || windowConfirm != nil || passwordSheet != nil || renameDevice != nil ||
            aboutOpen || supportOpen || alert != nil
    }
    @Published var toast: AppToast?
    let updates = AppUpdates()
    @Published var isCheckingUpdates = false
    // 手动检查的每个阶段都是独立事件，同一轮刷新中收到结果也不能覆盖开始提示。
    let updateCheckNotices = PassthroughSubject<AppToast, Never>()
    @Published var progressHint: String?
    /// 灵动岛的设备结果逐条发送，不经 SwiftUI 合并相邻的状态变化。
    let deviceResults = PassthroughSubject<DeviceNotice.Result, Never>()
    var deviceNoticeWindow = DeviceNoticeWindow()

    // 托盘面板按需创建。断开提示从事件到达时开始计时，稍后打开只显示尚未过期的消息。
    @Published private(set) var trayDisconnects = IslandNoticeQueue()

    func enqueueTrayDisconnect(_ result: DeviceNotice.Result) {
        let wasEmpty = trayDisconnects.current == nil
        trayDisconnects.enqueueDeviceResult(result)
        guard wasEmpty else { return }
        Task { [weak self] in
            while let deadline = self?.trayDisconnects.deadline {
                do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
                self?.trayDisconnects.advance()
            }
        }
    }
    // 整盘消失和 diskutil 返回的先后顺序不固定，推出失败时才补发已收到的断开提示。
    struct PendingEjection {
        var disconnect: DeviceNotice.Result?
        var didDisconnect = false
    }
    var pendingEjections: [String: PendingEjection] = [:]
    @Published var islandBatches: [BatchNotice] = [] {
        didSet {
            // 被过滤的批次也留在执行列表里，不能在下一卷重新判定。
            let previous = Set(oldValue.map(\.id))
            visibleIslandBatchIDs.formIntersection(islandBatches.map(\.id))
            for batch in islandBatches where !previous.contains(batch.id) {
                if !settings.dynamicIslandHints || deviceNoticeWindow.admit(batch.notice.key(.progress), batchID: batch.id) {
                    visibleIslandBatchIDs.insert(batch.id)
                }
            }
        }
    }
    private var visibleIslandBatchIDs = Set<UUID>()

    var islandProgress: DeviceNotice.Result? {
        let batches = islandBatches.filter { visibleIslandBatchIDs.contains($0.id) }
        return bottomProgress.islandProgress(batches: batches, t: L10n.t)
    }
    @Published private(set) var isScanningDevices = false
    private var deviceScanDepth = 0
    @Published private(set) var didFinishDeviceScan = false
    @Published var languageStamp = 0
    @Published private(set) var fsKitControlPlane = NigateFSKitControlPlaneState.unavailable
    @Published private(set) var activitySnapshot = DeviceFleetStatus.ActivitySnapshot()
    var fleetActivity: DeviceFleetStatus.Activity { activitySnapshot.counts }

    // MARK: - 应用生命周期与各模块会话

    private(set) var quitPhase: AppQuitPhase = .idle
    var openMainWindow: (@MainActor () -> Void)?
    let windowLifecycle = AppWindowLifecycleState()
    let monitor = DiskMonitor()
    let dependencyWatch = DependencyWatch()
    let sleepGuard = SleepGuard()
    let scanQueue = DeviceScanQueue()
    let transitions = DeviceTransitions()
    let autoMount = AutoMountSession()
    private(set) lazy var activityMonitor = DeviceActivityMonitor(model: self)
    var bottomProgress = BottomProgressSession()

    // 菜单栏按操作类型显示；弹窗与执行队列交接时，同一操作只计一次。
    struct OperationRingState: Equatable {
        var actions: Set<DeviceAction> = []
        var isInteractive = false
    }
    @Published private(set) var operationRing = OperationRingState()
    private var interactiveOperations: [UUID: DeviceAction] = [:]

    func beginInteractiveAction(_ action: DeviceAction, owner: UUID) {
        interactiveOperations[owner] = action
        updateOperationRing()
    }

    func endInteractiveAction(owner: UUID) {
        guard interactiveOperations.removeValue(forKey: owner) != nil else { return }
        updateOperationRing()
    }

    func updateOperationRing() {
        var actions = Set(interactiveOperations.values)
        if let action = windowConfirm?.deviceAction { actions.insert(action) }
        if renameDevice != nil { actions.insert(.rename) }
        let state = OperationRingState(
            actions: actions.union(bottomProgress.activeActions), isInteractive: !actions.isEmpty
        )
        if operationRing != state { operationRing = state }
    }
    /// 格式化等输入或重新授权时没有进度提示，但仍需保留整盘占用。
    var formatBusyDisks = Set<String>()
    var lastPersistedSettings: AppSettings
    private var didStartBootstrap = false
    private var dependencyRecheckRequested = false
    /// 排队的补检默认静默；手动「检查依赖」不能被静默刷新吃掉。
    private var dependencyRecheckQuiet = true
    private var passwordContinuation: CheckedContinuation<String, Error>?
    private var passwordPresenceObservation: AnyCancellable?
    private var recentToasts: [String: Date] = [:]

    let saveSettings: (AppSettings) -> Void

    init(settings loaded: AppSettings = SettingsStore.load(),
         guideMode: GuidePackMode = .bundled,
         hasGuide: Bool = NigateLaunchOptions.includesGuide(
            arguments: CommandLine.arguments,
            guideResourceAvailable: L10n.resource("Help/help.md") != nil
         ),
         passwordStore: AdminPassword = AdminPassword(),
         readingDefaults: UserDefaults? = .standard,
         saveSettings: @escaping (AppSettings) -> Void = { SettingsStore.save($0) }) {
        self.passwordStore = passwordStore
        self.hasGuide = hasGuide
        switch guideMode {
        case .download where hasGuide:
            guidePack = HelpContentPack()
        default:
            guidePack = nil
            L10n.guideSource.set(guideMode == .bundled ? .bundled : .none)
        }
        guideAudio = hasGuide ? HelpGuideAudio() : nil
        guideReading = HelpReadingHistory(defaults: hasGuide && !NigateProfile.current.isFresh ? readingDefaults : nil)
        self.saveSettings = saveSettings
        settings = loaded
        lastPersistedSettings = loaded
        protectLocked = loaded.restoreStatusLock
        tab = startupTab
        L10n.apply(loaded.language)
        statusText = L10n.t("status.checking")
        guidePack?.didChange = { [weak self] in
            guard let self else { return }
            guideAudio?.stop()
            HelpCyberpunkHeading.resetArtwork()
            guideAudio = HelpGuideAudio()
        }
        // 挂载服务也可能在后台清除密码，界面只需重新查询有无缓存。
        passwordPresenceObservation = NotificationCenter.default.publisher(for: AdminPassword.presenceDidChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
    }

    func startBootstrap() {
        guard !didStartBootstrap, quitPhase == .idle else { return }
        didStartBootstrap = true
        // 初始化属于应用生命周期，不随主窗口关闭或重建取消。
        Task { await bootstrap() }
    }

    private func bootstrap() async {
        // 旧服务名下的历史条目只删不读，绝不触碰用户选择的新永久条目。
        Task.detached(priority: .utility) { LoginKeychainResidue.delete() }
        TrayController.shared.attach(self)
        sleepGuard.onDiskActivityChange = { [weak self] _ in
            self?.publishDiskActivity()
        }
        applyAppearance()
        // 登录项注册可能同步阻塞主线程，等首帧后再处理。
        scheduleLoginItemRegistration()
        sleepGuard.setMode(settings.sleepMode, disks: [])
        // 标题栏也需要逐盘活动信息；托盘开关只控制状态灯。
        sleepGuard.setDiskActivityMonitoring(true)
        lastPersistedSettings = settings
        monitor.start(
            onAppeared: { [weak self] parent in
                Task { @MainActor in self?.noteDiskArrival(parent) }
            },
            onDisappeared: { [weak self] bsdName in
                Task { @MainActor in
                    self?.notePhysicalRemoval(bsdName: bsdName)
                }
            }
        ) { [weak self] in
            Task { @MainActor in
                await self?.refreshDevices()
            }
        }
        dependencyWatch.start { [weak self] in
            Task { @MainActor in
                await self?.refreshDependencies(quiet: true)
            }
        }
        await refreshDevicesAtStartup { await refreshDependencies() }
        guard quitPhase != .exiting else { return }
        activityMonitor.start()
    }

    func setQuitPhase(_ phase: AppQuitPhase) {
        quitPhase = phase
    }

    func shutdown() {
        if quitPhase != .exiting { quitPhase = .exiting }
        guideReading.flush()
        guideAudio?.stop()
        activityMonitor.stop()
        monitor.stop()
        dependencyWatch.stop()
        sleepGuard.stop()
        TrayController.shared.tearDown()
        sessionDidLock()
        PasswordMemory.forget()
        mountAuthorization.revoke()
        // quitImmediately 使用 _exit，不能依赖 applicationWillTerminate 或析构清理。
        NigateProfile.current.discardIfTemporary()
    }

    // MARK: - 依赖探测

    func refreshFSKitControlPlane() async {
        let state = await FSKitControlPlaneService.probe()
        fsKitControlPlane = state
        MountBackendPolicy.updateControlPlaneState(state)
    }

    func refreshDependencies(quiet: Bool = false) async {
        guard !isCheckingDependencies else {
            dependencyRecheckRequested = true
            if !quiet { dependencyRecheckQuiet = false }
            return
        }
        isCheckingDependencies = true
        var quiet = quiet
        defer { isCheckingDependencies = false }
        repeat {
            if !quiet {
                statusText = L10n.t("status.checking")
                await refreshFSKitControlPlane()
            }
            dependencies = await DependencyService.check()
            dependencyWatch.sync(extraFiles: [dependencies.ntfs3gPath].compactMap { $0 })
            updateStatus()
            guard dependencyRecheckRequested else { return }
            quiet = dependencyRecheckQuiet
            dependencyRecheckRequested = false
            dependencyRecheckQuiet = true
        } while true
    }

    // MARK: - 界面状态发布

    func beginDeviceScan(background: Bool = false) {
        if deviceScanDepth == 0 { scanQueue.keepsEmptyState = background }
        deviceScanDepth += 1
        isScanningDevices = true
        sleepGuard.setDiskActivitySuspended(true)
        publishDiskActivity()
    }

    func endDeviceScan(published: Bool = false) {
        if deviceScanDepth > 0 { deviceScanDepth -= 1 }
        if deviceScanDepth == 0 { scanQueue.keepsEmptyState = false }
        isScanningDevices = deviceScanDepth > 0
        if published { didFinishDeviceScan = true }
        sleepGuard.setDiskActivitySuspended(false)
        publishDiskActivity()
    }

    func publishActivity(_ snapshot: DeviceFleetStatus.ActivitySnapshot) {
        guard snapshot != activitySnapshot else { return }
        let countsChanged = snapshot.counts != fleetActivity
        activitySnapshot = snapshot
        if countsChanged { updateStatus() }
        // 总数不变时，活动也可能从只读卷切到可读写卷。
        TrayController.shared.reload()
    }

    func showToast(_ message: String, isError: Bool = false, now: Date = Date()) {
        guard ToastDedup.shouldPresent(message, recent: recentToasts, now: now) else { return }
        recentToasts[message] = now
        toast = AppToast(text: message, isError: isError)
    }
}

// MARK: - 管理员确认

struct PasswordSheetState: Identifiable {
    let id = UUID()
    let title: String
    let remember: Bool
    let retention: PasswordRetention
}

extension AppModel {
    func askPassword(
        _ key: String, _ params: [String: String], for action: DeviceAction, owner: UUID
    ) async throws -> String {
        guard settings.authorizationMode == .password else {
            throw AppError.userMessage(L10n.systemAuthorizationUnavailable)
        }
        guard !passwordStorageBusy, passwordContinuation == nil else { throw AppError.passwordRequestInProgress }
        let mode = settings.passwordRetention
        let remember = settings.rememberPassword
        let decision: PasswordAskDecision
        if remember && mode == .permanent {
            let generation = passwordGeneration
            passwordStorageBusy = true
            defer { passwordStorageBusy = false }
            let saved = try await passwordStore.readPermanent()
            guard generation == passwordGeneration, settings.authorizationMode == .password,
                  settings.passwordRetention == mode, settings.rememberPassword, !Task.isCancelled else {
                throw AppError.cancelled
            }
            permanentPasswordPresent = saved != nil
            decision = PasswordAskPolicy.decide(remember: remember, remembered: saved)
        } else {
            decision = PasswordAskPolicy.decide(remember: remember, remembered: PasswordMemory.read())
        }
        if case .useRemembered(let saved) = decision { return saved }
        return try await requestPassword(for: action, owner: owner) {
            TrayController.shared.dismiss()
            revealMainWindow()
            return PasswordSheetState(title: L10n.t(key, params), remember: remember, retention: mode)
        }
    }

    func requestPassword(
        for action: DeviceAction, owner: UUID, present: () -> PasswordSheetState
    ) async throws -> String {
        guard passwordContinuation == nil else {
            throw AppError.passwordRequestInProgress
        }
        return try await withCheckedThrowingContinuation { continuation in
            passwordContinuation = continuation
            beginInteractiveAction(action, owner: owner)
            passwordSheet = present()
        }
    }

    func submitPassword(_ value: String, remember: Bool, retention: PasswordRetention) {
        guard let requestID = passwordSheet?.id, passwordContinuation != nil, !passwordValidationInProgress else { return }
        let initialMode = settings.passwordRetention
        passwordValidationInProgress = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { passwordValidationInProgress = false }
            guard passwordSheet?.id == requestID else { return }
            do {
                if value.isEmpty { throw AppError.emptyPassword }
                _ = try? await Shell.run("/usr/bin/sudo", ["-K"], timeout: 3)
                guard passwordSheet?.id == requestID else { return }
                _ = try await Privilege.sudo(["-v"], password: value, timeout: 8)
                // 锁屏取消尚未验证完的请求。不能用过期结果更改偏好或回填密码。
                guard passwordSheet?.id == requestID else { return }
                guard settings.passwordRetention == initialMode else { throw AppError.cancelled }
                try await applyVerifiedPassword(value, remember: remember, retention: retention)
                guard passwordSheet?.id == requestID else { return }
                finishPassword(.success(value))
            } catch {
                guard passwordSheet?.id == requestID else { return }
                finishPassword(.failure(error))
            }
        }
    }

    func applyVerifiedPassword(_ value: String, remember: Bool, retention: PasswordRetention) async throws {
        guard remember else {
            // 忽略弹窗中未确认的保存方式，仅记住复选框状态。
            if settings.rememberPassword {
                settings.rememberPassword = false
                persist()
            }
            return
        }
        try await applyPasswordRetention(retention, verified: value)
    }

    func sessionDidLock() {
        passwordGeneration &+= 1
        if passwordContinuation != nil { finishPassword(.failure(AppError.cancelled)) }
    }

    func cancelPassword(for id: UUID? = nil) {
        guard !passwordValidationInProgress else { return }
        if let id, passwordSheet?.id != id { return }
        guard passwordContinuation != nil else {
            passwordSheet = nil
            return
        }
        finishPassword(.failure(AppError.cancelled))
    }

    func refreshPasswordPresence() async {
        guard settings.passwordRetention == .permanent, !passwordStorageBusy else { return }
        let generation = passwordGeneration
        let present = await passwordStore.hasPermanentPassword()
        guard generation == passwordGeneration, !Task.isCancelled else { return }
        permanentPasswordPresent = present
    }

    func selectPasswordRetention(_ mode: PasswordRetention) {
        guard canChangeAuthorization, settings.passwordRetention != mode else { return }
        Task {
            guard canChangeAuthorization else { return }
            do { try await applyPasswordRetention(mode) }
            catch { reportPasswordStorageError(error) }
        }
    }

    /// 仅在用户主动选择永久保存时，将已验证的密码移入钥匙串。
    /// 离开永久模式先删除条目，失败时保留原偏好和「忘记」入口。
    func applyPasswordRetention(_ mode: PasswordRetention, verified: String? = nil) async throws {
        guard settings.authorizationMode == .password, !passwordStorageBusy,
              PasswordRetention.available(isFresh: NigateProfile.current.isFresh).contains(mode)
        else { throw AppError.cancelled }
        passwordStorageBusy = true
        defer { passwordStorageBusy = false }
        passwordGeneration &+= 1
        let generation = passwordGeneration
        let previous = settings.passwordRetention
        if mode == .permanent {
            if let value = verified ?? PasswordMemory.read() {
                try await passwordStore.savePermanent(value)
                permanentPasswordPresent = true
            }
            PasswordMemory.forget()
        } else if previous == .permanent {
            try await passwordStore.deletePermanent()
            permanentPasswordPresent = false
        }
        guard settings.passwordRetention == previous, settings.authorizationMode == .password else {
            throw AppError.cancelled
        }
        // 已完成的钥匙串写入或删除必须与设置一致，避免锁屏后找不到「忘记」入口。
        if previous != mode || (verified != nil && !settings.rememberPassword) {
            settings.passwordRetention = mode
            if verified != nil { settings.rememberPassword = true }
            persist()
        }
        // 如果在等待钥匙串时锁屏，不能再把已取消请求的密码填回内存。
        guard generation == passwordGeneration else { throw AppError.cancelled }
        if let verified, mode == .session {
            PasswordMemory.remember(verified)
        }
    }

    func forgetPassword() async throws {
        guard !passwordStorageBusy else { throw AppError.passwordRequestInProgress }
        passwordGeneration &+= 1
        PasswordMemory.forget()
        if settings.passwordRetention == .permanent {
            passwordStorageBusy = true
            defer { passwordStorageBusy = false }
            try await passwordStore.deletePermanent()
            permanentPasswordPresent = false
        }
    }

    func reportPasswordStorageError(_ error: Error) {
        if case AppError.cancelled = error { return }
        alert = AppAlert(title: L10n.t("settings.passwordRetention"),
                         message: L10n.t("settings.passwordKeychainError"), kind: .error)
    }

    func deleteSavedPassword() {
        guard canChangeAuthorization else { return }
        Task {
            do {
                try await forgetPassword()
                showToast(L10n.t("settings.deletePasswordSuccess"))
            } catch { reportPasswordStorageError(error) }
        }
    }

    private func finishPassword(_ result: Result<String, Error>) {
        let continuation = passwordContinuation
        passwordContinuation = nil
        passwordSheet = nil
        switch result {
        case .success(let value): continuation?.resume(returning: value)
        case .failure(let error): continuation?.resume(throwing: error)
        }
    }
}
