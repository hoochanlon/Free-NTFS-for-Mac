import Foundation
import AppKit
import Darwin
import ServiceManagement
import NigateFSKitCore

enum AppQuitPhase: Equatable {
    case idle
    case confirming
    case exiting
}

/// 退出确认只是挡住界面。扫描结果仍要落到设备列表。
/// 只有进程真的在退出时才丢掉这次扫描。
enum DeviceScanCommit: Equatable {
    case publish
    case publishWithoutSideEffects
    case drop

    static func decide(_ phase: AppQuitPhase) -> DeviceScanCommit {
        switch phase {
        case .idle: return .publish
        case .confirming: return .publishWithoutSideEffects
        case .exiting: return .drop
        }
    }

    var allowsScan: Bool { self != .drop }
}

/// 确认框把启动扫描推迟时，不能把「还没扫完」画成「没有设备」。
enum DeviceListAppearance: Equatable {
    case cards
    case scanning
    case empty

    static func decide(
        deviceCount: Int,
        isScanning: Bool,
        didFinish: Bool,
        rescanPending: Bool,
        quitPhase: AppQuitPhase
    ) -> DeviceListAppearance {
        if deviceCount > 0 { return .cards }
        if isScanning || !didFinish || rescanPending { return .scanning }
        if quitPhase == .confirming { return .scanning }
        return .empty
    }
}

enum DockPresence {
    enum Action: Equatable {
        case show
        case hide
        case exit
        case leave
    }

    /// 杀进程前先让 Dock 摘图标。窗口还在就改 accessory，图标会留成「正在后台运行」。
    enum ExitPrep: Equatable {
        case hideWindowsThenDrop
        case drop
        case none
    }

    /// regular 只许和看得见的主窗口同时存在。
    /// 退出确认画在主窗口上，窗口起来时要把 Dock 装回来。
    static func action(phase: AppQuitPhase, windowVisible: Bool, policyIsRegular: Bool) -> Action {
        switch phase {
        case .exiting:
            return .leave
        case .confirming, .idle:
            if windowVisible { return policyIsRegular ? .leave : .show }
            return policyIsRegular ? .hide : .leave
        }
    }

    static func exitPrep(windowVisible: Bool, policyIsRegular: Bool) -> ExitPrep {
        if windowVisible { return .hideWindowsThenDrop }
        if policyIsRegular { return .drop }
        return .none
    }
}

/// 标题栏、托盘、Cmd+Q 共用。还没进入 exiting 就必须先确认，不能因为没有主窗口就直接杀进程。
enum QuitRequest: Equatable {
    case exitNow
    case presentConfirm

    static func decide(phase: AppQuitPhase, didHardExit: Bool) -> QuitRequest {
        if phase == .exiting || didHardExit { return .exitNow }
        return .presentConfirm
    }
}

/// 确认只画在主窗口。窗口还在就继续等；窗口没起来或被拆掉才杀进程。
enum QuitConfirmWatchdog: Equatable {
    case keep
    case exit

    static func decide(confirmOpen: Bool, mainWindowVisible: Bool) -> QuitConfirmWatchdog {
        if confirmOpen && mainWindowVisible { return .keep }
        return .exit
    }
}

private struct CapacityProbe: Sendable {
    var devicePath: String
    var volume: String
    var previous: Capacity?
}

@MainActor
final class AppModel: ObservableObject {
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
    /// 删除密码、修复、格式化、推出、重置。和关于、重命名一样走系统 sheet。退出确认不在这里。
    @Published var windowConfirm: WindowConfirm?
    /// 退出一旦离开 idle，就不能再收进菜单栏。确认前关窗口会被系统当成「留在后台」。
    private(set) var quitPhase: AppQuitPhase = .idle
    var openMainWindow: (@MainActor () -> Void)?
    @Published var renameDevice: NTFSDevice?
    @Published var toast: String?
    /// 同一句成功提示短时间内只出现一次。连续插盘时第二次挂载不会把底部再弹一遍。
    private var recentToasts: [String: Date] = [:]
    /// 长操作（格式化、只读转读写、读写转只读）期间停在窗口下方，不走 toast 的短时消失。
    @Published var progressHint: String?
    /// 底部提示的会话。多块盘同时转读写时叠在一起，结束一块不能把另一块清掉。
    private var bottomProgress = BottomProgress.Session()
    @Published private(set) var isScanningDevices = false
    @Published private(set) var didFinishDeviceScan = false
    @Published var languageStamp = 0
    /// 供 Settings / Dependencies 观察；MountBackendPolicy 同步持有同一快照。
    @Published private(set) var fsKitControlPlane = NigateFSKitControlPlaneState.unavailable

    let monitor = DiskMonitor()
    let dependencyWatch = DependencyWatch()
    let sleepGuard = SleepGuard()
    private var dependencyRecheckRequested = false
    /// 排队的补检默认静默；手动「检查依赖」不能被静默刷新吃掉。
    private var dependencyRecheckQuiet = true
    private var attempted = Set<String>()
    private var cooldown: [String: Date] = [:]
    private var inProgress = Set<String>()
    private var passwordContinuation: CheckedContinuation<String, Error>?
    private var rescanRequested = false
    /// 正在扫描时又来了插盘事件：把「要自动转读写」记下来，不能跟这次 applyAutoMount:false 一起丢掉。
    private var rescanWantsAutoMount = false
    /// 自动转读写闸门：禁止 run→refresh→applyAutoMount 嵌套再挂一遍同盘分区。
    private var autoMountRunning = false
    private var autoMountQueued = false
    private var autoMountQueuedExplicit = false
    private var knownNTFSDevices: [String: NTFSDevice] = [:]
    /// 只读↔读写期间钉住卡片。按分区路径记，不能拿整盘一把锁把隔壁分区冻住。
    private var switchPins: [String: DeviceListPin.Pin] = [:]
    private var pinReleaseSeq: [String: UInt64] = [:]
    /// 占用不跟挂载事件走。拷文件时每秒读一次 statfs，数字没变就不发布。
    /// statfs 在后台线程做：FUSE 卡住时不能堵住主线程，否则退出关了窗口却走不到进程结束。
    private var capacityTimer: Timer?
    private var capacityRefreshInFlight = false
    private var capacityActivitySampler = CapacityActivitySampler()
    private var activityTracker = DiskActivityTracker()
    private var activityExpiryTimer: Timer?
    /// 托盘灯和占用条用这份判断。删除优先于写入。
    @Published private(set) var diskActivity: DiskActivityKind = .idle
    /// 用于 persist 差分：避免每次切换休眠都 unregister 登录项 / 重建整棵 UI。
    private var lastPersistedSettings: AppSettings?
    /// 关窗口后的收起序号。退出或再次打开主窗口时，迟到的 accessory 切换必须作废。
    private var withdrawSeq: UInt64 = 0
    /// 确认框还没画出来就消失时，用序号丢掉过期的检查。
    private var quitWatchSeq: UInt64 = 0
    private var didHardExit = false
    private var didStartBootstrap = false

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
        // 托盘先于依赖探测和设备扫描出现。扫完再 attach 会空等几秒。
        TrayController.shared.attach(self)
        sleepGuard.onTransferChange = { [weak self] _ in
            self?.publishDiskActivity()
        }
        applyAppearance()
        // register/unregister 会同步卡住主线程。放在首帧之后，
        // 否则启动期间的退出点击和看门狗都进不了 run loop。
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
        // 依赖页是默认首页：探测与首扫并行。设备列表仍马上开始，退出确认才挡得住「没有设备」。
        async let firstScan: Void = refreshDevices(applyAutoMount: false)
        await refreshDependencies()
        await firstScan
        await refreshDevices()
        guard quitPhase != .exiting else { return }
        startCapacityRefresh()
    }

    /// 探测扩展安装/启用态，注入 MountBackendPolicy；Settings 与挂载路径共用此快照。
    func refreshFSKitControlPlane() async {
        let state = await FSKitControlPlaneService.probe()
        fsKitControlPlane = state
        MountBackendPolicy.updateControlPlaneState(state)
        normalizeMountBackendIfNeeded()
    }

    func shutdown() {
        if quitPhase != .exiting { quitPhase = .exiting }
        capacityTimer?.invalidate()
        capacityTimer = nil
        capacityRefreshInFlight = false
        activityExpiryTimer?.invalidate()
        activityExpiryTimer = nil
        volumeCopies.watch([])
        monitor.stop()
        dependencyWatch.stop()
        sleepGuard.stop()
        TrayController.shared.tearDown()
    }

    private func startCapacityRefresh() {
        capacityTimer?.invalidate()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.volumeCopies.refresh()
                self?.refreshLiveCapacity()
            }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        capacityTimer = timer
    }

    private func refreshLiveCapacity() {
        guard quitPhase == .idle, !capacityRefreshInFlight, !isScanningDevices else { return }
        let probes = devices.compactMap { device -> CapacityProbe? in
            guard device.isMounted, !device.isUnmounted, !device.volume.isEmpty,
                  DiskSafety.deviceNodePresent(device.devicePath) else { return nil }
            return CapacityProbe(devicePath: device.devicePath, volume: device.volume, previous: device.capacity)
        }
        guard !probes.isEmpty else { return }
        capacityRefreshInFlight = true
        Task.detached { [weak self] in
            var samples: [String: Capacity] = [:]
            for probe in probes {
                if let capacity = VolumeStat.capacity(
                    volume: probe.volume,
                    devicePath: probe.devicePath,
                    previous: probe.previous
                ) {
                    samples[probe.devicePath] = capacity
                }
            }
            await self?.applyLiveCapacity(samples)
        }
    }

    private func applyLiveCapacity(_ samples: [String: Capacity]) {
        capacityRefreshInFlight = false
        guard quitPhase == .idle else { return }
        let activities = capacityActivitySampler.activities(devices, samples: samples)
        if !activities.isEmpty {
            let now = Date()
            for (path, kind) in activities {
                activityTracker.note(kind, for: path, at: now)
            }
            publishDiskActivity()
        }
        guard let next = CapacityRefresh.applying(devices, samples: samples) else { return }
        devices = next
        rememberNTFSDevices(next)
        TrayController.shared.reload()
    }

    func activity(for device: NTFSDevice) -> DiskActivityKind {
        activityTracker.kind(for: device.devicePath)
    }

    private lazy var volumeCopies = VolumeCopyMonitor { [weak self] in
        self?.updateActivityIndicator()
    }

    private func publishDiskActivity() {
        let mounted = devices.filter { $0.isMounted && !$0.isUnmounted }
        let mountedPaths = Set(mounted.map(\.devicePath))
        activityTracker.keepMounted(mountedPaths)
        capacityActivitySampler.keepMounted(mountedPaths)
        let paths = mounted.map(\.volume).filter { $0.hasPrefix("/") && $0 != "/" }
        volumeCopies.watch(quitPhase == .idle ? Set(paths) : [])
        updateActivityIndicator()
    }

    @Published private(set) var fleetActivity = DeviceFleetStatus.Activity(transferring: 0, deleting: 0)

    // 高优先级提示显示期间不覆盖为活动状态。
    var mixedActivityLines: [(text: String, kind: DiskActivityKind)] {
        guard statusText == fleetActivity.text else { return [] }
        return fleetActivity.mixedLines
    }

    private func updateActivityIndicator() {
        let activity = DeviceFleetStatus.Activity.tally(
            devices, ioDisks: sleepGuard.transferringDisks,
            copyingPaths: volumeCopies.copyingPaths, tracker: activityTracker
        )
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
        scheduleActivityExpiry()
    }

    private func scheduleActivityExpiry() {
        activityExpiryTimer?.invalidate()
        activityExpiryTimer = nil
        guard let expiry = activityTracker.nextExpiry() else { return }
        let delay = max(expiry.timeIntervalSinceNow, 0.05)
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.publishDiskActivity()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        activityExpiryTimer = timer
    }

    func persist() {
        let previous = lastPersistedSettings
        SettingsStore.save(settings)
        lastPersistedSettings = settings
        if previous?.savePassword == true, settings.savePassword == false {
            AdminPassword.forget()
        }

        // 只在语言真正变化时重建整棵 UI；每次点防止休眠都 stamp++ 会打断交互。
        // 标题状态和底部长提示是翻译结果，不是 key。换表之后必须重算，否则芯片会停在上一门语言。
        if previous?.language != settings.language {
            L10n.apply(settings.language)
            updateStatus()
            publishBottomProgress()
            languageStamp += 1
            TrayController.shared.reload()
        }
        if previous?.themeIsLight != settings.themeIsLight {
            applyAppearance()
        }
        // SMAppService register/unregister 可能同步卡住主线程，禁止每次 persist 都打。
        if previous?.autoStart != settings.autoStart {
            applyLoginItem()
        }
        if previous?.sleepMode != settings.sleepMode {
            sleepGuard.setMode(settings.sleepMode, disks: mountedWholeDisks())
        }
        if previous?.trayTransferPulse != settings.trayTransferPulse {
            sleepGuard.setTransferMonitoring(settings.trayTransferPulse)
            publishDiskActivity()
        }
    }

    func setTab(_ next: AppTab) {
        tab = next
    }

    func revealMainWindow() {
        guard quitPhase != .exiting else { return }
        withdrawSeq += 1
        let seq = withdrawSeq
        if let window = Self.visibleMainWindow() ?? Self.mainWindow() {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            if Self.visibleMainWindow() != nil {
                applyDockPresence()
                return
            }
        } else {
            openMainWindow?()
            NSApp.activate(ignoringOtherApps: true)
        }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.quitPhase != .exiting, self.withdrawSeq == seq else { return }
            (Self.visibleMainWindow() ?? Self.mainWindow())?.makeKeyAndOrderFront(nil)
            self.promoteDock(seq, attempt: 0)
        }
    }

    /// 主窗口真正出现之后才升为 regular。启动阶段提前占 Dock，慢启动会停在「正在后台运行」。
    func noteMainWindowOnScreen() {
        guard quitPhase != .exiting else { return }
        promoteDock(withdrawSeq, attempt: 0)
    }

    func bindOpenMainWindow(_ opener: @escaping @MainActor () -> Void) {
        openMainWindow = opener
    }

    /// 关红灯应收进菜单栏。退出确认或正在退出时不要切 accessory，否则 Dock 会留下「正在后台运行」。
    var suppressesTrayWithdraw: Bool { quitPhase != .idle }

    var deviceListAppearance: DeviceListAppearance {
        .decide(
            deviceCount: devices.count,
            isScanning: isScanningDevices,
            didFinish: didFinishDeviceScan,
            rescanPending: rescanRequested,
            quitPhase: quitPhase
        )
    }

    /// 标题栏、托盘、Cmd+Q 都走这里。确认之前不调用 terminate：
    /// 一旦取消，SwiftUI 会关掉窗口，之后每次退出都还是取消，进程就留在 Dock。
    /// 托盘点击退出也先拉起主窗口，确认只画在主界面上。
    func requestQuit() {
        switch QuitRequest.decide(phase: quitPhase, didHardExit: didHardExit) {
        case .exitNow:
            quitImmediately()
        case .presentConfirm:
            presentQuitConfirm()
        }
    }

    /// 确认只画在主窗口。没有窗口就先拉起来，关托盘不能把这次确认取消掉。
    func presentQuitConfirm() {
        guard quitPhase != .exiting, !didHardExit else { return }
        quitPhase = .confirming
        aboutOpen = false
        supportOpen = false
        passwordSheet = nil
        renameDevice = nil
        alert = nil
        windowConfirm = nil
        TrayController.shared.dismiss()
        quitConfirmOpen = true
        revealMainWindow()
        quitWatchSeq += 1
        let watch = quitWatchSeq
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self, self.quitPhase == .confirming, self.quitWatchSeq == watch else { return }
            let lost = QuitConfirmWatchdog.decide(
                confirmOpen: self.quitConfirmOpen,
                mainWindowVisible: Self.visibleMainWindow() != nil
            )
            if lost == .exit {
                self.quitImmediately()
            }
        }
    }

    func presentWindowConfirm(
        title: String,
        message: String = "",
        volumeRows: [String] = [],
        symbol: String,
        critical: Bool = false,
        confirmTitle: String,
        action: @escaping @MainActor () -> Void
    ) {
        guard quitPhase == .idle else { return }
        aboutOpen = false
        supportOpen = false
        passwordSheet = nil
        renameDevice = nil
        alert = nil
        TrayController.shared.dismiss()
        revealMainWindow()
        windowConfirm = WindowConfirm(
            title: title,
            message: message,
            volumeRows: volumeRows,
            symbol: symbol,
            critical: critical,
            confirmTitle: confirmTitle,
            action: action
        )
    }

    func cancelWindowConfirm() {
        windowConfirm = nil
    }

    func acceptWindowConfirm() {
        let action = windowConfirm?.action
        windowConfirm = nil
        action?()
    }

    func cancelQuit() {
        guard quitPhase != .exiting else { return }
        let resumeScan = rescanRequested || !didFinishDeviceScan || devices.isEmpty
        quitConfirmOpen = false
        quitPhase = .idle
        guard resumeScan else { return }
        Task { await refreshDevices() }
    }

    func confirmQuit() {
        quitConfirmOpen = false
        quitImmediately()
    }

    /// 不走 NSApp.terminate，也不走 exit()。atexit 里若还有 iostat / 窗口回调，系统会把进程收成「正在后台运行」。
    /// 重入也必须杀掉：第一次若卡在清理，第二次不能变成空操作。
    func quitImmediately() {
        if didHardExit {
            Darwin._exit(0)
        }
        didHardExit = true
        quitPhase = .exiting
        quitConfirmOpen = false
        let pid = ProcessInfo.processInfo.processIdentifier
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.2) {
            Darwin.kill(pid, SIGKILL)
        }
        dropDockIcon()
        shutdown()
        if NSApp.modalWindow != nil { NSApp.stopModal() }
        Darwin._exit(0)
    }

    func withdrawToTray() {
        guard quitPhase == .idle else { return }
        withdrawSeq += 1
        let seq = withdrawSeq
        DispatchQueue.main.async { [weak self] in
            self?.finishWithdraw(seq, attempt: 0)
        }
    }

    /// 等主窗口真正离开屏幕再改激活策略。窗口还在关闭时切 accessory，Dock 不会拿掉图标，只会写成「正在后台运行」。
    /// 慢启动时窗口可能超过 1 秒还不走。不能就此放弃，否则策略停在 regular，Dock 只剩后台项。
    private func finishWithdraw(_ seq: UInt64, attempt: Int) {
        guard quitPhase == .idle, withdrawSeq == seq else { return }
        let visible = Self.mainWindows().filter(\.isVisible)
        if !visible.isEmpty {
            if attempt == 20 || attempt >= 40 {
                visible.forEach { $0.orderOut(nil) }
            }
            let delay: TimeInterval = attempt < 40 ? 0.05 : 0.5
            let next = attempt < 40 ? attempt + 1 : attempt
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.finishWithdraw(seq, attempt: next)
            }
            return
        }
        if NSApp.activationPolicy() != .accessory {
            NSApp.setActivationPolicy(.accessory)
        }
        // 窗口没了但策略还停在 regular：Dock 会写成「正在后台运行」。继续摘，不要放弃。
        if NSApp.activationPolicy() == .regular, attempt < 60 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.finishWithdraw(seq, attempt: attempt + 1)
            }
        }
    }

    private func promoteDock(_ seq: UInt64, attempt: Int) {
        guard quitPhase != .exiting, withdrawSeq == seq else { return }
        if Self.visibleMainWindow() != nil {
            let shouldActivate = NSApp.activationPolicy() != .regular
            applyDockPresence()
            if shouldActivate {
                NSApp.activate(ignoringOtherApps: true)
                Self.visibleMainWindow()?.makeKeyAndOrderFront(nil)
            }
            return
        }
        // 慢启动时窗口可能晚好几秒才变成可见主窗口。在那之前保持菜单栏代理，不要抢先占 Dock。
        let delay: TimeInterval = attempt < 30 ? 0.05 : 0.5
        let next = attempt < 30 ? attempt + 1 : attempt
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.promoteDock(seq, attempt: next)
        }
    }

    /// 先藏窗口再降成 accessory。只改策略、窗口还在，Dock 会变成「正在后台运行」。
    private func dropDockIcon() {
        let prep = DockPresence.exitPrep(
            windowVisible: Self.visibleMainWindow() != nil,
            policyIsRegular: NSApp.activationPolicy() == .regular
        )
        guard prep != .none else { return }
        let windows = NSApp.windows
        windows.forEach { $0.orderOut(nil) }
        if NSApp.activationPolicy() != .accessory {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    private func applyDockPresence() {
        switch DockPresence.action(
            phase: quitPhase,
            windowVisible: Self.visibleMainWindow() != nil,
            policyIsRegular: NSApp.activationPolicy() == .regular
        ) {
        case .show:
            NSApp.setActivationPolicy(.regular)
        case .hide:
            NSApp.setActivationPolicy(.accessory)
        case .exit:
            quitImmediately()
        case .leave:
            break
        }
    }

    private static func isMainWindow(_ window: NSWindow) -> Bool {
        if window is NSPanel { return false }
        if window.title == "Nigate" || window.identifier?.rawValue == "main" { return true }
        // SwiftUI 写上 title / identifier 之前的那一帧。漏判会让 Dock 图标一直不出现。
        return window.level == .normal && window.frame.width > 200 && window.frame.height > 200
    }

    // 打开托盘会转移键盘焦点，不能用 isKeyWindow 判断主窗口是否仍在显示。
    var isMainWindowVisible: Bool { Self.visibleMainWindow() != nil }

    private static func visibleMainWindow() -> NSWindow? {
        NSApp.windows.first { window in
            isMainWindow(window)
                && window.isVisible
                && !window.isMiniaturized
                && window.frame.width > 200
                && window.frame.height > 200
        }
    }

    private static func mainWindows() -> [NSWindow] {
        NSApp.windows.filter(isMainWindow)
    }

    private static func mainWindow() -> NSWindow? {
        visibleMainWindow() ?? mainWindows().first
    }

    func cycleSleep() {
        guard !protectLocked else { return }
        let next: SleepMode
        switch settings.sleepMode {
        case .off: next = .always
        case .always: next = .smart
        case .smart: next = .off
        }
        settings.applySleepMode(next)
        // 休眠切换高频：只落盘 + 更新 guard，避免走完整 persist 差分之外的副作用路径。
        SettingsStore.save(settings)
        lastPersistedSettings = settings
        sleepGuard.setMode(next, disks: mountedWholeDisks())
    }

    func toggleProtect() {
        protectLocked.toggle()
        showToast(protectLocked ? L10n.t("app.protectLocked") : L10n.t("app.protectUnlocked"))
    }

    func toggleTheme() {
        settings.themeIsLight.toggle()
        persist()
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
                // 先刷新控制面，再汇总依赖状态，避免 UI 读到过期的 FSKit 可用性。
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

    func refreshDevices(applyAutoMount: Bool = true) async {
        guard DeviceScanCommit.decide(quitPhase).allowsScan else { return }
        if isScanningDevices {
            rescanRequested = true
            if applyAutoMount { rescanWantsAutoMount = true }
            return
        }
        await scanDevicesLocked()
        switch DeviceScanCommit.decide(quitPhase) {
        case .drop:
            return
        case .publishWithoutSideEffects:
            // 卡片已经写上。自动挂载会弹密码，等用户取消退出再做。
            rescanRequested = true
            if applyAutoMount { rescanWantsAutoMount = true }
            return
        case .publish:
            break
        }
        // autoMount 必须在 scanning 锁外：其内部 run → refreshDevicesAfterAction 还会再等 scanning。
        let wantsAuto = AutoMount.shouldApply(
            scanRequestedAuto: applyAutoMount,
            coalescedAuto: rescanWantsAutoMount
        )
        rescanWantsAutoMount = false
        if wantsAuto {
            await self.applyAutoMount(explicit: false)
        }
    }

    /// 只做挂载表扫描；调用方保证不在 autoMount / run 的嵌套路径里重入。
    private func scanDevicesLocked() async {
        isScanningDevices = true
        var published = false
        updateStatus()
        TrayController.shared.reload()
        defer {
            isScanningDevices = false
            if published { didFinishDeviceScan = true }
            updateStatus()
            TrayController.shared.reload()
        }
        repeat {
            if DeviceScanCommit.decide(quitPhase) == .drop { return }
            rescanRequested = false
            let knownDevices = Array(knownNTFSDevices.values) + devices
            let scanned = await DeviceScanner.scan(knownDevices: knownDevices)
            if Task.isCancelled {
                rescanRequested = true
                return
            }
            switch DeviceScanCommit.decide(quitPhase) {
            case .drop:
                // 进程正在退出：不能再拉起防休眠，也不能把刚拆掉的状态栏装回去。
                return
            case .publish, .publishWithoutSideEffects:
                // 确认框还在时也要出卡片。丢掉结果会把「还在扫描」记成「没有设备」。
                devices = pinnedDuringTransition(scanned)
                rememberNTFSDevices(devices)
                attempted = AutoMount.pruningStale(attempted, devices: devices)
                published = true
                updateStatus()
                publishDiskActivity()
                TrayController.shared.reload()
                publishBottomProgress()
                if DeviceScanCommit.decide(quitPhase) == .publish {
                    sleepGuard.setMode(settings.sleepMode, disks: mountedWholeDisks())
                } else {
                    rescanRequested = true
                }
            }
        } while rescanRequested && DeviceScanCommit.decide(quitPhase) == .publish
    }

    func perform(_ action: DeviceAction, on device: NTFSDevice, extra: String? = nil) {
        Task { await run(action, device, extra: extra) }
    }

    func runBatch(_ action: DeviceAction, title: String, symbol: String) {
        guard windowConfirm == nil, passwordSheet == nil,
              let batch = DeviceBatch(action, devices: devices) else { return }
        guard batch.requiresConfirmation(enabled: settings.confirmBatchActions) else {
            Task { await executeBatch(batch, title: title) }
            return
        }
        let prompt = L10n.t("devices.batchConfirm.\(action.rawValue)", ["count": String(batch.targets.count)])
        let volumes = batch.targets.map { device in
            let name = device.volumeName.split(whereSeparator: \.isNewline).joined(separator: " ")
            return "• \(name) (\(device.disk))"
        }
        presentWindowConfirm(
            title: title,
            message: prompt,
            volumeRows: volumes,
            symbol: symbol,
            critical: action == .unmount || action == .eject,
            confirmTitle: L10n.t("dialog.confirm")
        ) { [weak self] in
            Task { await self?.executeBatch(batch, title: title) }
        }
    }

    private func executeBatch(_ batch: DeviceBatch, title: String) async {
        guard quitPhase == .idle else { return }
        guard let targets = batch.validatedTargets(in: devices) else {
            alert = AppAlert(title: title, message: L10n.t("devices.batchConfirm.changed"), kind: .warning)
            return
        }
        switch batch.action {
        case .mount:
            noteRemounting(targets)
            noteMounting(targets)
        case .restore:
            noteRestoring(targets)
        case .unmount:
            noteUnmounting(targets)
        case .eject:
            noteEjecting(targets)
        default:
            return
        }
        for device in targets { await run(batch.action, device) }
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

    func openTerminalApp() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
            alert = AppAlert(
                title: L10n.t("dialog.error"),
                message: L10n.t("dependencies.openTerminalFailed"),
                kind: .error
            )
            return
        }
        if !NSWorkspace.shared.open(url) {
            alert = AppAlert(
                title: L10n.t("dialog.error"),
                message: L10n.t("dependencies.openTerminalFailed"),
                kind: .error
            )
        }
    }

    func openInstaller() {
        do {
            try Installer.openTerminal(language: settings.language)
            showToast(L10n.t("dependencies.autoInstallOpened"))
        } catch {
            alert = AppAlert(title: L10n.t("dialog.error"), message: L10n.t("dependencies.autoInstallFailed", ["error": error.localizedDescription]), kind: .error)
        }
    }

    func checkUpdates() async {
        showToast(L10n.t("about.checkingUpdates"))
        guard let url = URL(string: "https://api.github.com/repos/hoochanlon/Free-NTFS-for-Mac/releases/latest") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let tag = (json?["tag_name"] as? String)?.trimmingCharacters(in: CharacterSet(charactersIn: "v")) ?? ""
            if tag.isEmpty {
                showToast(L10n.t("about.invalidRelease"))
            } else if tag == appVersion {
                showToast(L10n.t("about.upToDate", ["version": appVersion]))
            } else {
                showToast(L10n.t("about.updateAvailable", ["version": tag]))
                if let page = URL(string: githubReleases) { NSWorkspace.shared.open(page) }
            }
        } catch {
            showToast(L10n.t("about.checkFailed"))
        }
    }

    private func run(_ action: DeviceAction, _ device: NTFSDevice, extra: String? = nil) async {
        var device = device
        if isDeviceBusy(device) {
            switch action {
            case .mount:
                clearRemountProgress(device)
                clearMountProgress(device)
                return
            case .restore:
                // 全读写还没放下忙锁时，全只读不能把这张卡从会话里丢掉。
                guard await waitUntilFree(device) else {
                    clearRestoreProgress(device)
                    return
                }
                if let live = devices.first(where: { $0.devicePath == device.devicePath }) {
                    device = live
                }
                guard device.isReadWrite else {
                    clearRestoreProgress(device)
                    return
                }
            case .unmount:
                guard await waitUntilFree(device) else {
                    clearUnmountProgress(device)
                    return
                }
                if let live = devices.first(where: { $0.devicePath == device.devicePath }) {
                    device = live
                }
                guard !device.needsMount else {
                    clearUnmountProgress(device)
                    return
                }
            case .eject:
                guard await waitUntilFree(device) else {
                    clearEjectProgress(device)
                    return
                }
                if let live = devices.first(where: { $0.devicePath == device.devicePath || $0.disk == device.disk }) {
                    device = live
                } else {
                    clearEjectProgress(device)
                    return
                }
            default:
                return
            }
        }
        // 嵌套 autoMount / 外层第二趟时，已读写分区不能再卸再挂，否则只读→读写会跳两次。
        if action == .mount {
            if let live = devices.first(where: { $0.devicePath == device.devicePath || $0.disk == device.disk }) {
                device = live
            }
            if device.isReadWrite {
                clearRemountProgress(device)
                clearMountProgress(device)
                return
            }
        }
        let busyKey = busyKey(for: action, device: device)
        // 赋值新 Set，保证 @Published 一定发通知（in-place mutate 在部分路径上 UI 不刷新）。
        markBusy(busyKey)
        pinSwitch(device, action)
        var busyReleased = false
        defer {
            // 兜底：任意提前退出都不会把整卡锁死在灰色。
            if !busyReleased { clearBusy(busyKey) }
            switch action {
            case .mount:
                clearRemountProgress(device)
                clearMountProgress(device)
            case .restore:
                clearRestoreProgress(device)
            case .unmount:
                clearUnmountProgress(device)
            case .eject:
                clearEjectProgress(device)
            case .format:
                clearFormatProgress(device)
            default:
                break
            }
            // 钉不能在动作结束瞬间摘掉：迟到的卸载通知还会再扫一次空表。
            if switchPins[device.devicePath] != nil {
                schedulePinRelease(device.devicePath)
            }
        }
        let service = MountService(backend: resolvedMountBackend()) { [weak self] key, params in
            guard let self else { throw AppError.cancelled }
            return try await self.askPassword(key, params)
        }
        // 实际磁盘操作结束后立刻解锁按钮；回读挂载表不再占用 busy（避免卡灰）。
        do {
            switch action {
            case .mount:
                noteRemounting([device])
                noteMounting([device])
                AutoMount.clearManualReadOnly(device, settings: &settings)
                persist()
                let mounted = try await service.mount(device)
                clearRemountProgress(device)
                clearMountProgress(device)
                showToast(mounted)
            case .unmount:
                noteUnmounting([device])
                showToast(try await service.unmount(device))
                clearUnmountProgress(device)
            case .restore:
                noteRestoring([device])
                AutoMount.markManualReadOnly(device, settings: &settings)
                cooldown[device.identity] = Date().addingTimeInterval(90)
                cooldown[device.disk] = Date().addingTimeInterval(90)
                persist()
                showToast(try await service.restore(device))
                clearRestoreProgress(device)
            case .reset:
                AutoMount.markManualReadOnly(device, settings: &settings)
                cooldown[device.identity] = Date().addingTimeInterval(90)
                cooldown[device.disk] = Date().addingTimeInterval(90)
                persist()
                showToast(try await service.reset(device))
            case .repair:
                showToast(try await service.repair(device))
            case .rename:
                showToast(try await service.rename(device, to: extra ?? device.volumeName))
            case .format:
                noteFormatting(device)
                let result = try await service.format(device)
                clearFormatProgress(device)
                showToast(result)
            case .eject:
                noteEjecting([device])
                showToast(try await service.eject(device))
                clearEjectProgress(device)
            }
            clearBusy(busyKey)
            busyReleased = true
            // 先乐观改本地列表 + 托盘，避免等 mount 表收敛前托盘仍显示旧橙/绿。
            applyOptimisticDeviceState(action, device, renamedTo: action == .rename ? extra : nil)
            // 还原/重置只读后禁止立刻 autoMount，否则会把刚挂上的只读又改成读写
            let skipAuto = action == .restore || action == .reset
            await refreshDevicesAfterAction(action, device: device, applyAutoMount: !skipAuto)
        } catch AppError.cancelled {
            clearBusy(busyKey)
            busyReleased = true
            dropSwitchPin(device.devicePath)
            showToast(L10n.t("messages.cancelled"))
            await refreshDevices(applyAutoMount: false)
        } catch {
            clearBusy(busyKey)
            busyReleased = true
            dropSwitchPin(device.devicePath)
            alert = AppAlert(title: L10n.t("dialog.error"), message: mapError(error, action: action, device: device), kind: .error)
            // 这一块失败了也要让同盘另一分区继续自动转读写；失败块已在 attempted 里，不会死循环。
            await refreshDevices(applyAutoMount: action == .mount)
        }
    }

    private func rememberNTFSDevices(_ devices: [NTFSDevice]) {
        var next = knownNTFSDevices
        let livePaths = Set(devices.map(\.devicePath))
        for var device in devices {
            if device.volumeUuid?.isEmpty != false,
               let knownUUID = next[device.devicePath]?.volumeUuid {
                device.volumeUuid = knownUUID
            }
            if device.partitionUuid?.isEmpty != false,
               let knownUUID = next[device.devicePath]?.partitionUuid {
                device.partitionUuid = knownUUID
            }
            next[device.devicePath] = device
        }
        // 扫描已确认不在列表里、且 /dev 节点也没了：物理拔出，不再靠 known 回填。
        for path in next.keys where !livePaths.contains(path) {
            if !DiskSafety.deviceNodePresent(path) {
                DiskSafety.clearMountMarker(disk: path)
                next.removeValue(forKey: path)
            }
        }
        knownNTFSDevices = next
    }

    /// DiskArbitration 物理消失：不等 diskutil/mount 回读，立刻摘卡。
    /// 读写中途猛拔时，挂载表与 FUSE 标记会残留数秒，全量扫描会被 diskutil 超时拖住。
    private func notePhysicalRemoval(bsdName: String) {
        guard quitPhase != .exiting else { return }
        let gone: (NTFSDevice) -> Bool = {
            DiskSafety.isRemovedByDisappearance(deviceDisk: $0.disk, disappearedBSDName: bsdName)
        }
        let removed = devices.filter(gone)
        let removedKnown = knownNTFSDevices.values.filter(gone)
        guard !removed.isEmpty || !removedKnown.isEmpty else { return }

        devices.removeAll(where: gone)
        for item in removed + removedKnown {
            knownNTFSDevices.removeValue(forKey: item.devicePath)
            DiskSafety.clearMountMarker(disk: item.disk)
            dropSwitchPin(item.devicePath)
            bottomProgress = BottomProgress.removingDeviceAfterDisappearance(bottomProgress, id: item.devicePath)
            clearBusy(item.devicePath)
            if !BottomProgress.isFormatting(bottomProgress, parentDisk: item.parentDisk) {
                clearBusy(item.parentDisk)
            }
        }
        if DiskSafety.isWholeDisk("/dev/\(bsdName)") {
            dropPins(onParent: bsdName)
        }
        attempted = AutoMount.pruningStale(attempted, devices: devices)
        publishBottomProgress()
        updateStatus()
        TrayController.shared.syncAfterAction()
        if quitPhase == .idle {
            sleepGuard.setMode(settings.sleepMode, disks: mountedWholeDisks())
        }
    }

    func isDeviceBusy(_ device: NTFSDevice) -> Bool {
        busyDisks.contains(device.devicePath) || busyDisks.contains(device.parentDisk)
    }

    private func busyKey(for action: DeviceAction, device: NTFSDevice) -> String {
        switch action {
        case .format, .eject:
            return device.parentDisk
        default:
            return device.devicePath
        }
    }

    private func markBusy(_ diskKey: String) {
        var next = busyDisks
        next.insert(diskKey)
        busyDisks = next
    }

    private func pinSwitch(_ device: NTFSDevice, _ action: DeviceAction) {
        let key = device.devicePath
        pinReleaseSeq[key, default: 0] += 1
        switch action {
        case .eject, .format:
            dropPins(onParent: device.parentDisk)
        default:
            switchPins[key] = DeviceListPin.Pin(
                devicePath: device.devicePath,
                parentDisk: device.parentDisk,
                action: action
            )
        }
    }

    private func dropSwitchPin(_ devicePath: String) {
        pinReleaseSeq[devicePath, default: 0] += 1
        switchPins.removeValue(forKey: devicePath)
    }

    private func dropPins(onParent parent: String) {
        let keys = switchPins.compactMap { $0.value.parentDisk == parent ? $0.key : nil }
        for key in keys { dropSwitchPin(key) }
    }

    /// 动作已经结束，再留一小段钉，挡住 DiskMonitor 排队过来的卸载空扫描。
    private func schedulePinRelease(_ devicePath: String, after seconds: Double = 3) {
        let seq = (pinReleaseSeq[devicePath] ?? 0) + 1
        pinReleaseSeq[devicePath] = seq
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard pinReleaseSeq[devicePath] == seq else { return }
            switchPins.removeValue(forKey: devicePath)
        }
    }

    private func clearBusy(_ diskKey: String) {
        var next = busyDisks
        next.remove(diskKey)
        busyDisks = next
    }

    /// 操作成功后立刻改 devices，托盘图标无需等 diskutil/mount 回读。
    private func applyOptimisticDeviceState(_ action: DeviceAction, _ device: NTFSDevice, renamedTo: String? = nil) {
        let match: (NTFSDevice) -> Bool = {
            $0.devicePath == device.devicePath || $0.disk == device.disk
        }
        switch action {
        case .mount:
            if let idx = devices.firstIndex(where: match) {
                devices[idx].isReadOnly = false
                devices[idx].isMounted = true
                devices[idx].isUnmounted = false
            }
        case .restore, .reset:
            if let idx = devices.firstIndex(where: match) {
                devices[idx].isReadOnly = true
                devices[idx].isMounted = true
                devices[idx].isUnmounted = false
            }
            if action == .restore {
                bottomProgress = BottomProgress.removingRestore(bottomProgress, id: device.devicePath)
            }
        case .unmount:
            if let idx = devices.firstIndex(where: match) {
                devices[idx].isMounted = false
                devices[idx].isUnmounted = true
                devices[idx].isReadOnly = true
                devices[idx].volume = ""
                knownNTFSDevices[devices[idx].devicePath] = devices[idx]
            }
            bottomProgress = BottomProgress.removingUnmount(bottomProgress, id: device.devicePath)
        case .eject, .format:
            dropPins(onParent: device.parentDisk)
            devices.removeAll(where: match)
            knownNTFSDevices.removeValue(forKey: device.devicePath)
            if action == .eject {
                bottomProgress = BottomProgress.removingEject(bottomProgress, id: device.devicePath)
            }
        case .rename:
            let trimmed = renamedTo?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !trimmed.isEmpty, trimmed != device.volumeName,
                  let idx = devices.firstIndex(where: match) else { break }
            devices[idx].volumeName = trimmed
            knownNTFSDevices[devices[idx].devicePath] = devices[idx]
            if var pin = switchPins[device.devicePath] {
                pin.expectedVolumeName = trimmed
                switchPins[device.devicePath] = pin
            }
        case .repair:
            break
        }
        rememberNTFSDevices(devices)
        updateStatus()
        TrayController.shared.syncAfterAction()
        if action == .mount {
            bottomProgress = BottomProgress.removingRemount(bottomProgress, id: device.devicePath)
            bottomProgress = BottomProgress.removingMount(bottomProgress, id: device.devicePath)
        }
        publishBottomProgress()
    }

    /// 卸载/重挂瞬间扫描常会漏掉分区或扫到未挂载态；未收敛前钉住当前卡片。
    private func pinnedDuringTransition(_ scanned: [NTFSDevice]) -> [NTFSDevice] {
        DeviceListPin.merge(scanned: scanned, held: devices, pins: Array(switchPins.values))
    }

    /// 挂载表偶发滞后：短重试直到状态与操作预期一致，再交给常规刷新。
    private func refreshDevicesAfterAction(
        _ action: DeviceAction,
        device: NTFSDevice,
        applyAutoMount shouldAutoMount: Bool
    ) async {
        let volumeUuid = device.volumeUuid
        let partitionUuid = device.partitionUuid
        let disk = device.disk
        let path = device.devicePath

        func matches(_ list: [NTFSDevice]) -> Bool {
            let found = list.first { $0.devicePath == path }
            if action == .eject || action == .format { return found == nil }
            guard let found, found.disk == disk else { return false }
            if let volumeUuid, !volumeUuid.isEmpty,
               let foundUUID = found.volumeUuid, foundUUID != volumeUuid { return false }
            if let partitionUuid, !partitionUuid.isEmpty,
               let foundUUID = found.partitionUuid, foundUUID != partitionUuid { return false }
            switch action {
            case .mount:
                return found.isReadWrite
            case .restore, .reset:
                return found.isMounted && found.isReadOnly
            case .unmount:
                return found.isUnmounted || !found.isMounted
            case .rename:
                guard found.isMounted, !found.isUnmounted else { return false }
                guard let expected = switchPins[device.devicePath]?.expectedVolumeName, !expected.isEmpty else {
                    return true
                }
                return found.volumeName == expected
            default:
                return true
            }
        }

        // repair 没有可对照的瞬时目标。rename 的目标卷标已经写进乐观态，
        // 扫描对上之前不能把旧挂载表盖回去。
        switch action {
        case .mount, .restore, .reset, .unmount, .eject, .format, .rename:
            break
        default:
            await refreshDevices(applyAutoMount: shouldAutoMount)
            return
        }

        // 占用 scanning，合并期间 DiskMonitor 触发的刷新，避免旧结果盖住乐观态。
        // 等既有扫描结束；若对方卡在旧死锁路径，最多等 ~2s 后抢锁，避免按钮永久灰。
        var waited = 0
        while isScanningDevices, waited < 40 {
            rescanRequested = true
            try? await Task.sleep(nanoseconds: 50_000_000)
            waited += 1
        }
        isScanningDevices = true
        var pendingRescan = false

        // 最多约 1.5s。未收敛前不覆盖乐观状态，避免托盘绿/橙来回跳。
        for attempt in 0..<10 {
            let knownDevices = Array(knownNTFSDevices.values) + devices
            let scanned = await DeviceScanner.scan(knownDevices: knownDevices)
            if DeviceScanCommit.decide(quitPhase) == .drop { break }
            let merged = pinnedDuringTransition(scanned)
            if matches(scanned) || attempt == 9 {
                devices = merged
                rememberNTFSDevices(merged)
                updateStatus()
                publishDiskActivity()
                publishBottomProgress()
                if DeviceScanCommit.decide(quitPhase) == .publish {
                    sleepGuard.setMode(settings.sleepMode, disks: mountedWholeDisks())
                    TrayController.shared.syncAfterAction()
                } else {
                    TrayController.shared.reload()
                    rescanRequested = true
                }
                break
            }
            try? await Task.sleep(nanoseconds: 150_000_000)
        }

        pendingRescan = rescanRequested
        rescanRequested = false
        isScanningDevices = false
        switch DeviceScanCommit.decide(quitPhase) {
        case .drop:
            return
        case .publishWithoutSideEffects:
            rescanRequested = true
            return
        case .publish:
            break
        }

        // autoMount / 追加 refresh 必须在释放 scanning 之后，否则嵌套 run 会再等 scanning → 死锁。
        // 转读写过程中 DiskMonitor 几乎总会排队：不能因此把同盘后到的只读分区漏掉。
        if pendingRescan {
            await refreshDevices(applyAutoMount: shouldAutoMount)
        } else if shouldAutoMount {
            await applyAutoMount(explicit: false)
        }
    }

    private func applyAutoMount(explicit: Bool) async {
        guard quitPhase == .idle else { return }
        // 外层已在串行挂 [A,B] 时，A 成功后的 refresh→applyAutoMount 只能排队；
        // 若嵌套执行，B 会被挂两次（只读→读写过程跳两遍）。
        switch AutoMount.admit(running: autoMountRunning) {
        case .queue:
            autoMountQueued = true
            if explicit { autoMountQueuedExplicit = true }
            return
        case .enter:
            break
        }
        autoMountRunning = true
        defer { autoMountRunning = false }

        var passExplicit = explicit
        repeat {
            autoMountQueued = false
            let explicitPass = passExplicit || autoMountQueuedExplicit
            autoMountQueuedExplicit = false
            passExplicit = false

            let targets = AutoMount.targets(
                devices: devices,
                settings: settings,
                attempted: attempted,
                cooldown: cooldown,
                inProgress: inProgress,
                explicit: explicitPass
            )
            let known = devices
            let keysFor: (NTFSDevice) -> Set<String> = { device in
                Set(
                    known
                        .filter { $0.sameMount(as: device) }
                        .flatMap(AutoMount.recordKeys)
                        + AutoMount.recordKeys(device)
                )
            }
            let pending = targets.filter { device in
                if isDeviceBusy(device) || switchPins[device.devicePath] != nil { return false }
                if !explicitPass && keysFor(device).contains(where: { attempted.contains($0) || inProgress.contains($0) }) {
                    return false
                }
                return true
            }
            noteRemounting(pending)
            for var device in pending {
                if let live = devices.first(where: { $0.devicePath == device.devicePath || $0.disk == device.disk }) {
                    device = live
                }
                // 已被外层/嵌套路径挂成读写：记 attempted 并跳过，禁止再卸再挂。
                if device.isReadWrite {
                    for key in keysFor(device) { attempted.insert(key) }
                    clearRemountProgress(device)
                    clearMountProgress(device)
                    continue
                }
                let keys = keysFor(device)
                for key in keys {
                    attempted.insert(key)
                    inProgress.insert(key)
                }
                defer {
                    for key in keys { inProgress.remove(key) }
                }
                guard quitPhase == .idle else {
                    for leftover in pending { clearRemountProgress(leftover) }
                    return
                }
                await run(.mount, device)
            }
        } while AutoMount.shouldContinue(queued: autoMountQueued) && quitPhase == .idle
    }

    private func showToast(_ message: String, now: Date = Date()) {
        guard ToastDedup.shouldPresent(message, recent: recentToasts, now: now) else { return }
        recentToasts[message] = now
        toast = message
    }

    private func noteRemounting(_ devices: [NTFSDevice]) {
        let items = BottomProgress.remountItems(from: devices)
        guard !items.isEmpty else { return }
        bottomProgress = BottomProgress.insertingRemounts(bottomProgress, items)
        publishBottomProgress()
    }

    private func noteRestoring(_ devices: [NTFSDevice]) {
        let items = BottomProgress.restoreItems(from: devices)
        guard !items.isEmpty else { return }
        bottomProgress = BottomProgress.insertingRestores(bottomProgress, items)
        publishBottomProgress()
    }

    private func noteMounting(_ devices: [NTFSDevice]) {
        let items = BottomProgress.mountItems(from: devices)
        guard !items.isEmpty else { return }
        bottomProgress = BottomProgress.insertingMounts(bottomProgress, items)
        publishBottomProgress()
    }

    private func noteUnmounting(_ devices: [NTFSDevice]) {
        let items = BottomProgress.unmountItems(from: devices)
        guard !items.isEmpty else { return }
        bottomProgress = BottomProgress.insertingUnmounts(bottomProgress, items)
        publishBottomProgress()
    }

    private func noteEjecting(_ devices: [NTFSDevice]) {
        let items = BottomProgress.ejectItems(from: devices)
        guard !items.isEmpty else { return }
        bottomProgress = BottomProgress.insertingEjects(bottomProgress, items)
        publishBottomProgress()
    }

    private func noteFormatting(_ device: NTFSDevice) {
        let name = device.volumeName.isEmpty ? device.disk : device.volumeName
        bottomProgress = BottomProgress.insertingFormat(bottomProgress, id: device.devicePath, name: name)
        publishBottomProgress()
    }

    private func clearRemountProgress(_ device: NTFSDevice) {
        bottomProgress = BottomProgress.removingRemount(bottomProgress, id: device.devicePath)
        publishBottomProgress()
    }

    private func clearRestoreProgress(_ device: NTFSDevice) {
        bottomProgress = BottomProgress.removingRestore(bottomProgress, id: device.devicePath)
        publishBottomProgress()
    }

    private func clearMountProgress(_ device: NTFSDevice) {
        bottomProgress = BottomProgress.removingMount(bottomProgress, id: device.devicePath)
        publishBottomProgress()
    }

    private func clearUnmountProgress(_ device: NTFSDevice) {
        bottomProgress = BottomProgress.removingUnmount(bottomProgress, id: device.devicePath)
        publishBottomProgress()
    }

    private func clearEjectProgress(_ device: NTFSDevice) {
        bottomProgress = BottomProgress.removingEject(bottomProgress, id: device.devicePath)
        publishBottomProgress()
    }

    private func clearFormatProgress(_ device: NTFSDevice) {
        bottomProgress = BottomProgress.removingFormat(bottomProgress, id: device.devicePath)
        publishBottomProgress()
    }

    private func publishBottomProgress() {
        bottomProgress = BottomProgress.droppingFinishedRemounts(bottomProgress, devices: devices)
        bottomProgress = BottomProgress.droppingFinishedRestores(bottomProgress, devices: devices)
        bottomProgress = BottomProgress.droppingFinishedMounts(bottomProgress, devices: devices)
        bottomProgress = BottomProgress.droppingFinishedUnmounts(bottomProgress, devices: devices)
        bottomProgress = BottomProgress.droppingFinishedEjects(bottomProgress, devices: devices)
        progressHint = BottomProgress.text(BottomProgress.kind(bottomProgress)) { key, params in
            L10n.t(key, params)
        }
    }

    /// 全只读撞上正在转读写的同一分区时，等忙锁放下再还原，不能直接跳过。
    private func waitUntilFree(_ device: NTFSDevice, tries: Int = 200) async -> Bool {
        var waited = 0
        while isDeviceBusy(device), waited < tries {
            try? await Task.sleep(nanoseconds: 150_000_000)
            waited += 1
        }
        return !isDeviceBusy(device)
    }

    private func askPassword(_ key: String, _ params: [String: String]) async throws -> String {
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

    private func finishPassword(_ result: Result<String, Error>) {
        let continuation = passwordContinuation
        passwordContinuation = nil
        passwordSheet = nil
        switch result {
        case .success(let value): continuation?.resume(returning: value)
        case .failure(let error): continuation?.resume(throwing: error)
        }
    }

    private func resolvedMountBackend() -> NigateMountBackend {
        let resolved = MountBackendPolicy.sanitize(settings.mountBackend)
        if resolved != settings.mountBackend {
            settings.mountBackend = resolved
            persist()
        }
        return resolved
    }

    /// 启动时纠正不可用的 FSKit 选择（扩展开关开着 ≠ 控制面可挂载）。
    private func normalizeMountBackendIfNeeded() {
        let resolved = MountBackendPolicy.sanitize(settings.mountBackend)
        guard resolved != settings.mountBackend else { return }
        settings.mountBackend = resolved
        persist()
    }

    private func updateStatus() {
        if !dependencies.isProbed {
            statusText = L10n.t("status.checking")
            return
        }
        if dependencies.missingCore {
            statusText = L10n.t("status.missingDeps")
            return
        }
        switch deviceListAppearance {
        case .scanning:
            statusText = L10n.t("status.scanningDevices")
            return
        case .empty:
            statusText = L10n.t("status.waitingDevices")
            return
        case .cards:
            break
        }
        statusText = fleetActivity.text ?? DeviceFleetStatus.text(devices: devices)
    }

    private func mountedWholeDisks() -> [String] {
        Array(Set(devices.filter { $0.isMounted && !$0.isUnmounted }.map(\.parentDisk))).sorted()
    }

    private func applyAppearance() {
        NSApp.appearance = NSAppearance(named: settings.themeIsLight ? .aqua : .darkAqua)
        TrayController.shared.reload()
    }

    private func scheduleLoginItemRegistration() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard quitPhase != .exiting else { return }
            applyLoginItem()
        }
    }

    private func applyLoginItem() {
        if #available(macOS 13.0, *) {
            do {
                if settings.autoStart {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {}
        }
    }

    private func mapError(_ error: Error, action: DeviceAction, device: NTFSDevice) -> String {
        if NTFSMountIssue.isUnclean(error) {
            return L10n.t("messages.mountUnclean")
        }
        if let app = error as? AppError, case .unmountNotPermitted = app {
            return L10n.t("messages.unmountNotPermitted")
        }
        // 旧路径仍可能抛 AppError.failed("umount: ... Operation not permitted")
        if VolumeUnmount.classify(error.localizedDescription) == .notPermitted {
            return L10n.t("messages.unmountNotPermitted")
        }
        if let app = error as? AppError, let code = app.code {
            if code.hasPrefix("REPAIR_UNMOUNT_FAILED:") {
                return L10n.t("messages.repairUnmountFailed", ["error": String(code.dropFirst("REPAIR_UNMOUNT_FAILED:".count))])
            }
            if code.hasPrefix("REPAIR_FILESYSTEM_FAILED:") {
                return L10n.t("messages.repairFilesystemFailed", ["error": String(code.dropFirst("REPAIR_FILESYSTEM_FAILED:".count))])
            }
            if code.hasPrefix("REPAIR_REMOUNT_FAILED:") {
                return L10n.t("messages.repairRemountFailed", ["error": String(code.dropFirst("REPAIR_REMOUNT_FAILED:".count))])
            }
            if code == "RENAME_INVALID_NAME" { return L10n.t("messages.renameInvalidName") }
            if code == "RENAME_TOOL_MISSING" { return L10n.t("messages.renameToolMissing") }
            if code.hasPrefix("RENAME_UNMOUNT_FAILED:") {
                return L10n.t("messages.renameUnmountFailed", ["error": String(code.dropFirst("RENAME_UNMOUNT_FAILED:".count))])
            }
            if code.hasPrefix("RENAME_LABEL_FAILED:") {
                // 脏卷/校验标记导致写标失败：引导 Windows chkdsk，避免把 ntfslabel 英文原文甩给用户。
                return L10n.t("messages.renameFailedNeedChkdsk")
            }
            if code.hasPrefix("RENAME_REMOUNT_FAILED:") {
                return L10n.t("messages.renameRemountFailed", ["error": String(code.dropFirst("RENAME_REMOUNT_FAILED:".count))])
            }
            if code == "FORMAT_NOT_ALLOWED" { return L10n.t("messages.formatNotAllowed") }
            if code == "FORMAT_TOOL_MISSING" { return L10n.t("messages.formatToolMissing") }
            return code
        }
        return error.localizedDescription
    }
}

struct PasswordSheetState: Identifiable {
    let id = UUID()
    var title: String
    var savePassword: Bool
}

enum ToastDedup {
    /// 一次挂载要几秒。窗口盖住「挂完一条又挂同一卷」的第二声，不盖住下一次真正的插拔。
    static let window: TimeInterval = 15

    static func shouldPresent(_ message: String, recent: [String: Date], now: Date) -> Bool {
        guard let seen = recent[message] else { return true }
        return now.timeIntervalSince(seen) >= window
    }
}
