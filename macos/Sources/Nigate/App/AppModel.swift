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

    @Published var settings: AppSettings
    @Published var devices: [NTFSDevice] = []
    @Published var dependencies = DependencyStatus()
    @Published private(set) var isCheckingDependencies = false
    @Published var tab: AppTab
    @Published var statusText = ""
    @Published var protectLocked = false
    @Published var busyDisks: Set<String> = []
    @Published var passwordSheet: PasswordSheetState?
    @Published private(set) var passwordValidationInProgress = false
    @Published var alert: AppAlert?
    @Published var aboutOpen = false
    @Published var supportOpen = false
    @Published var quitConfirmOpen = false
    /// 操作确认走系统 sheet，退出确认只画在主窗口。
    @Published var windowConfirm: WindowConfirm?
    @Published var renameDevice: NTFSDevice?
    @Published var toast: String?
    @Published var progressHint: String?
    @Published private(set) var isScanningDevices = false
    @Published private(set) var didFinishDeviceScan = false
    @Published var languageStamp = 0
    @Published private(set) var fsKitControlPlane = NigateFSKitControlPlaneState.unavailable
    @Published private(set) var diskActivity: DiskActivityKind = .idle
    @Published private(set) var fleetActivity = DeviceFleetStatus.Activity(transferring: 0, deleting: 0)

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
    var lastPersistedSettings: AppSettings
    private var didStartBootstrap = false
    private var dependencyRecheckRequested = false
    /// 排队的补检默认静默；手动「检查依赖」不能被静默刷新吃掉。
    private var dependencyRecheckQuiet = true
    private var passwordContinuation: CheckedContinuation<String, Error>?
    private var recentToasts: [String: Date] = [:]

    init() {
        let loaded = SettingsStore.load()
        settings = loaded
        lastPersistedSettings = loaded
        tab = loaded.startupTab
        L10n.apply(loaded.language)
        statusText = L10n.t("status.checking")
    }

    func startBootstrap() {
        guard !didStartBootstrap, quitPhase == .idle else { return }
        didStartBootstrap = true
        // 初始化属于应用生命周期，不随主窗口关闭或重建取消。
        Task { await bootstrap() }
    }

    private func bootstrap() async {
        TrayController.shared.attach(self)
        sleepGuard.onTransferChange = { [weak self] _ in
            self?.publishDiskActivity()
        }
        applyAppearance()
        // 登录项注册可能同步阻塞主线程，等首帧后再处理。
        scheduleLoginItemRegistration()
        sleepGuard.setMode(settings.sleepMode, disks: [])
        // 标题栏也需要逐盘活动信息；托盘开关只控制状态灯。
        sleepGuard.setTransferMonitoring(true)
        lastPersistedSettings = settings
        monitor.start(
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
        // 探测与首扫并行，等两者完成后才允许自动挂载。
        async let firstScan: Void = refreshDevices(applyAutoMount: false)
        await refreshDependencies()
        await firstScan
        await refreshDevices()
        guard quitPhase != .exiting else { return }
        activityMonitor.start()
    }

    func setQuitPhase(_ phase: AppQuitPhase) {
        quitPhase = phase
    }

    func shutdown() {
        if quitPhase != .exiting { quitPhase = .exiting }
        activityMonitor.stop()
        monitor.stop()
        dependencyWatch.stop()
        sleepGuard.stop()
        TrayController.shared.tearDown()
    }

    // MARK: - 依赖探测

    func refreshFSKitControlPlane() async {
        let state = await FSKitControlPlaneService.probe()
        fsKitControlPlane = state
        MountBackendPolicy.updateControlPlaneState(state)
        _ = resolvedMountBackend()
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

    func beginDeviceScan() {
        isScanningDevices = true
    }

    func endDeviceScan(published: Bool = false) {
        isScanningDevices = false
        if published { didFinishDeviceScan = true }
    }

    func publishActivity(_ activity: DeviceFleetStatus.Activity) {
        // 两台设备先后完成时，灯色不变，标题上的数量仍须更新。
        let activityChanged = activity != fleetActivity
        if activityChanged {
            fleetActivity = activity
            updateStatus()
        }
        let next = settings.trayTransferPulse ? activity.kind : .idle
        let indicatorChanged = diskActivity != next
        if indicatorChanged { diskActivity = next }
        if activityChanged || indicatorChanged {
            TrayController.shared.reload(activity: activity)
        }
    }

    func showToast(_ message: String, now: Date = Date()) {
        guard ToastDedup.shouldPresent(message, recent: recentToasts, now: now) else { return }
        recentToasts[message] = now
        toast = message
    }
}

// MARK: - 管理员确认

struct PasswordSheetState: Identifiable {
    let id = UUID()
    var title: String
    var savePassword: Bool
}

extension AppModel {
    func askPassword(_ key: String, _ params: [String: String]) async throws -> String {
        switch PasswordAskPolicy.decide(savePassword: settings.savePassword, remembered: AdminPassword.remembered()) {
        case .useRemembered(let saved):
            return saved
        case .prompt:
            break
        }
        guard passwordContinuation == nil else {
            throw AppError.passwordRequestInProgress
        }
        return try await withCheckedThrowingContinuation { continuation in
            passwordContinuation = continuation
            TrayController.shared.dismiss()
            revealMainWindow()
            passwordSheet = PasswordSheetState(
                title: L10n.t(key, params),
                savePassword: settings.savePassword
            )
        }
    }

    func submitPassword(_ value: String, save: Bool) {
        guard passwordContinuation != nil, !passwordValidationInProgress else { return }
        settings.savePassword = save
        persist()
        passwordValidationInProgress = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { passwordValidationInProgress = false }
            do {
                if value.isEmpty { throw AppError.emptyPassword }
                _ = try? await Shell.run("/usr/bin/sudo", ["-K"], timeout: 3)
                _ = try await Privilege.sudo(["-v"], password: value, timeout: 8)
                if save {
                    AdminPassword.remember(value)
                } else {
                    AdminPassword.forget()
                }
                finishPassword(.success(value))
            } catch AppError.incorrectPassword {
                AdminPassword.forget()
                finishPassword(.failure(AppError.incorrectPassword))
            } catch {
                finishPassword(.failure(error))
            }
        }
    }

    func cancelPassword() {
        guard !passwordValidationInProgress else { return }
        guard passwordContinuation != nil else {
            passwordSheet = nil
            return
        }
        finishPassword(.failure(AppError.cancelled))
    }

    func deleteSavedPassword() {
        AdminPassword.forget()
        showToast(L10n.t("settings.deletePasswordSuccess"))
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
