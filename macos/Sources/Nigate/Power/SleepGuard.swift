import AppKit
import Foundation
import IOKit.pwr_mgt

/// iostat 设备行：每盘三个数 KB/t、tps、MB/s。
enum SleepIOStats {
    /// 磁盘活动门槛：避开 Spotlight / diskutil / FUSE 心跳的零星 I/O。
    static let busyTPS = 8.0
    static let busyMBs = 0.1

    static func numericRows(in text: String) -> [[Double]] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            let nums = line.split(whereSeparator: \.isWhitespace).compactMap { Double($0) }
            guard nums.count >= 3, nums.count % 3 == 0 else { return nil }
            return Array(nums)
        }
    }

    static func isBusy(_ row: [Double]) -> Bool {
        var i = 0
        while i + 2 < row.count {
            if row[i + 1] >= busyTPS || row[i + 2] >= busyMBs { return true }
            i += 3
        }
        return false
    }
}

@MainActor
final class SleepGuard {
    private var displayAssertion = IOPMAssertionID(0)
    private var systemAssertion = IOPMAssertionID(0)
    private var hasDisplayAssertion = false
    private var hasSystemAssertion = false
    private var activity: NSObjectProtocol?
    private var caffeinate: Process?
    enum IostatEvent {
        case output(String)
        case exited
    }
    typealias IostatHandler = @MainActor @Sendable (IostatEvent) -> Void
    typealias IostatLauncher = @MainActor ([String], @escaping IostatHandler) throws -> @MainActor () -> Void

    /// 每次启动独占一份解析状态。用实例身份隔离已排队的旧输出和退出通知。
    private final class IostatSession {
        let disks: [String]
        var cancel: (@MainActor () -> Void)?
        var partialLine = ""
        var skipBootstrap = true
        var columns: [String]
        var idleSamples: [String: Int] = [:]

        init(disks: [String]) {
            self.disks = disks
            columns = disks
        }
    }

    private let launchIostat: IostatLauncher
    private let holdOverride: ((Bool) -> Void)?
    private var session: IostatSession?
    private var mode: SleepMode = .off
    private var disks: [String] = []
    private var diskActivityMonitoring = false
    /// 全量扫描会让 diskutil 碰到每块盘；这段时间的整盘吞吐不能当成用户活动。
    private var diskActivitySuspendCount = 0
    private var diskActivitySuspended: Bool { diskActivitySuspendCount > 0 }
    /// 扫描结束后，当前这一秒的 iostat 仍含探测 I/O。
    private var skipDiskActivitySamples = 0
    private(set) var activeDisks: Set<String> = []
    var hasDiskActivity: Bool { !activeDisks.isEmpty }
    var onDiskActivityChange: ((Set<String>) -> Void)?

    private var idleTimer: Timer?
    private var wakeObserver: NSObjectProtocol?
    private var screenSleepObserver: NSObjectProtocol?
    private var wantHold = false
    private var busyStreak = 0
    /// stop() 之后禁止再拉起 iostat / 断言。退出时扫描回调还会再调 setMode。
    private var retired = false
    private let idleHold: TimeInterval = 20
    private let assertionName = "Nigate Prevent Sleep" as CFString

    init(launchIostat: @escaping IostatLauncher, hold: @escaping (Bool) -> Void) {
        self.launchIostat = launchIostat
        holdOverride = hold
    }

    init() {
        launchIostat = Self.runIostat
        holdOverride = nil
        let center = NSWorkspace.shared.notificationCenter
        wakeObserver = center.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reacquireIfAlways()
            }
        }
        screenSleepObserver = center.addObserver(
            forName: NSWorkspace.screensDidSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reacquireIfAlways()
            }
        }
    }

    var isActive: Bool { wantHold && (hasDisplayAssertion || hasSystemAssertion || caffeinate?.isRunning == true) }

    func setMode(_ mode: SleepMode, disks: [String]) {
        guard !retired else { return }
        self.disks = Set(disks).sorted()
        if self.mode != mode {
            self.mode = mode
            resetSmartTracking()
            holdIdle(mode == .always)
        }
        reconcileIostat()
    }

    func setDiskActivityMonitoring(_ enabled: Bool) {
        guard !retired, diskActivityMonitoring != enabled else { return }
        diskActivityMonitoring = enabled
        reconcileIostat()
        if !enabled {
            skipDiskActivitySamples = 0
            session?.idleSamples.removeAll()
            reportDiskActivity([])
        }
    }

    func setDiskActivitySuspended(_ suspended: Bool) {
        guard !retired else { return }
        if suspended {
            diskActivitySuspendCount += 1
            guard diskActivitySuspendCount == 1 else { return }
            skipDiskActivitySamples = 0
            session?.idleSamples.removeAll()
            reportDiskActivity([])
            return
        }
        guard diskActivitySuspendCount > 0 else { return }
        diskActivitySuspendCount -= 1
        if diskActivitySuspendCount == 0 {
            skipDiskActivitySamples = 2
        }
    }

    private func reportDiskActivity(_ active: Set<String>) {
        guard activeDisks != active else { return }
        activeDisks = active
        onDiskActivityChange?(active)
    }

    func stop() {
        guard !retired else { return }
        retired = true
        mode = .off
        diskActivityMonitoring = false
        resetSmartTracking()
        holdIdle(false)
        stopIostat()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        if let screenSleepObserver { NSWorkspace.shared.notificationCenter.removeObserver(screenSleepObserver) }
        wakeObserver = nil
        screenSleepObserver = nil
    }

    private func resetSmartTracking() {
        idleTimer?.invalidate()
        idleTimer = nil
        busyStreak = 0
    }

    private func holdIdle(_ on: Bool) {
        guard on || wantHold else { return }
        wantHold = on
        if let holdOverride {
            holdOverride(on)
        } else if on {
            acquire()
        } else {
            release()
        }
    }

    private func reacquireIfAlways() {
        guard mode == .always, wantHold else { return }
        releaseAssertionsAndFallback()
        acquire()
    }

    private func acquire() {
        let displayOK = ensureAssertion(
            type: kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            id: &displayAssertion,
            held: &hasDisplayAssertion
        )
        let systemOK = ensureAssertion(
            type: kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            id: &systemAssertion,
            held: &hasSystemAssertion
        )
        ensureActivity()
        if displayOK {
            if systemOK { stopCaffeinate() }
            return
        }
        startCaffeinate()
    }

    private func release() {
        releaseAssertionsAndFallback()
        endActivity()
    }

    private func releaseAssertionsAndFallback() {
        if hasDisplayAssertion {
            IOPMAssertionRelease(displayAssertion)
            hasDisplayAssertion = false
            displayAssertion = 0
        }
        if hasSystemAssertion {
            IOPMAssertionRelease(systemAssertion)
            hasSystemAssertion = false
            systemAssertion = 0
        }
        stopCaffeinate()
    }

    private func ensureAssertion(
        type: CFString,
        id: inout IOPMAssertionID,
        held: inout Bool
    ) -> Bool {
        if held { return true }
        var newID = IOPMAssertionID(0)
        let status = IOPMAssertionCreateWithName(
            type,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            assertionName,
            &newID
        )
        guard status == kIOReturnSuccess else { return false }
        id = newID
        held = true
        return true
    }

    private func ensureActivity() {
        if activity != nil { return }
        activity = ProcessInfo.processInfo.beginActivity(
            options: [
                .idleDisplaySleepDisabled,
                .idleSystemSleepDisabled
            ],
            reason: "Nigate prevent sleep"
        )
    }

    private func endActivity() {
        if let activity {
            ProcessInfo.processInfo.endActivity(activity)
            self.activity = nil
        }
    }

    private func startCaffeinate() {
        if caffeinate?.isRunning == true { return }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        proc.arguments = ["-d", "-i", "-m"]
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        proc.qualityOfService = .userInitiated
        proc.terminationHandler = { [weak self] finished in
            Task { @MainActor [weak self] in
                // 上一轮的退出回调可能晚于重新开启，不能清掉新进程或再拉起一份。
                guard let self, !self.retired, self.caffeinate === finished else { return }
                self.caffeinate = nil
                guard self.wantHold, !self.hasDisplayAssertion else { return }
                self.startCaffeinate()
            }
        }
        do {
            try proc.run()
            caffeinate = proc
        } catch {
            caffeinate = nil
        }
    }

    private func stopCaffeinate() {
        guard let proc = caffeinate else { return }
        caffeinate = nil
        Self.end(proc)
    }

    private var needsIostat: Bool {
        !retired && !disks.isEmpty && (mode == .smart || diskActivityMonitoring)
    }

    private func reconcileIostat() {
        if needsIostat, session?.disks == disks { return }
        stopIostat()
        // 清除磁盘活动状态会同步回调，调用方可能已修改配置或停止服务。
        guard needsIostat, session == nil else { return }
        let next = IostatSession(disks: disks)
        session = next
        do {
            next.cancel = try launchIostat(disks) { [weak self, weak next] event in
                guard let self, let next, self.session === next else { return }
                switch event {
                case .output(let text):
                    self.ingest(text, from: next)
                case .exited:
                    self.stopIostat()
                    self.reconcileIostat()
                }
            }
        } catch {
            stopIostat()
        }
    }

    private func stopIostat() {
        guard let old = session else { return }
        session = nil
        old.cancel?()
        if mode == .smart {
            resetSmartTracking()
            holdIdle(false)
        }
        reportDiskActivity([])
    }

    private static func runIostat(_ disks: [String], handler: @escaping IostatHandler) throws -> @MainActor () -> Void {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/iostat")
        proc.arguments = ["-d", "-w", "1", "-n", "\(disks.count)"] + disks
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        let handle = pipe.fileHandleForReading
        handle.readabilityHandler = { file in
            let data = file.availableData
            guard !data.isEmpty else {
                file.readabilityHandler = nil
                return
            }
            let text = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async { handler(.output(text)) }
        }
        proc.terminationHandler = { _ in
            DispatchQueue.main.async { handler(.exited) }
        }
        do {
            try proc.run()
        } catch {
            handle.readabilityHandler = nil
            throw error
        }
        return {
            handle.readabilityHandler = nil
            end(proc)
        }
    }

    /// SIGTERM 之后立刻 SIGKILL。iostat / caffeinate 若还活着，退出会被系统收成后台运行。
    private static func end(_ proc: Process) {
        proc.terminationHandler = nil
        guard proc.isRunning else { return }
        proc.terminate()
        if proc.isRunning {
            Darwin.kill(proc.processIdentifier, SIGKILL)
        }
    }

    private func ingest(_ text: String, from source: IostatSession) {
        // 管道可能分割一行，也可能一次送来多秒的数据。按完整行依次处理。
        source.partialLine += text
        guard let last = source.partialLine.lastIndex(where: \.isNewline) else { return }
        let complete = String(source.partialLine[...last])
        source.partialLine.removeSubrange(...last)
        for line in complete.split(whereSeparator: \.isNewline) {
            guard session === source else { return }
            let fields = line.split(whereSeparator: \.isWhitespace)
            if fields.first?.hasPrefix("disk") == true {
                // iostat 可按系统顺序输出，且会重复表头。保留未知列的位置，不能把后续列错配给其他盘。
                source.columns = fields.map(String.init)
                continue
            }
            guard let row = SleepIOStats.numericRows(in: String(line)).first else { continue }
            if source.skipBootstrap {
                // 每个进程只有首行是开机至今的平均值。
                source.skipBootstrap = false
                continue
            }
            guard row.count == source.columns.count * 3 else { continue }
            var busy: Set<String> = []
            for (index, disk) in source.columns.enumerated() where source.disks.contains(disk) {
                let offset = index * 3
                if SleepIOStats.isBusy(Array(row[offset..<(offset + 3)])) { busy.insert(disk) }
            }
            if mode == .smart { trackSmartSample(!busy.isEmpty) }
            if diskActivityMonitoring { trackDiskActivitySample(busy, from: source) }
        }
    }

    private func trackDiskActivitySample(_ busy: Set<String>, from source: IostatSession) {
        guard !diskActivitySuspended else { return }
        if skipDiskActivitySamples > 0 {
            skipDiskActivitySamples -= 1
            return
        }
        // 每盘单独跨过缓存写回的短暂停顿，另一块盘持续繁忙不应延长本盘的保持时间。
        for disk in busy { source.idleSamples[disk] = 0 }
        for disk in activeDisks.subtracting(busy) {
            let idle = source.idleSamples[disk, default: 0] + 1
            source.idleSamples[disk] = TimeInterval(idle) < DiskActivity.hold ? idle : nil
        }
        reportDiskActivity(Set(source.idleSamples.keys))
    }

    private func trackSmartSample(_ busy: Bool) {
        guard busy else {
            busyStreak = 0
            return
        }
        busyStreak += 1
        if busyStreak >= 2 { holdIdle(true) }
        guard wantHold else { return }

        // 只从最后一次忙样本起延迟释放；空闲样本不延后计时。
        idleTimer?.invalidate()
        let timer = Timer(timeInterval: idleHold, repeats: false) { [weak self] _ in
            // 仅注册到主 RunLoop，同步释放，避免排队的旧回调释放新断言。
            MainActor.assumeIsolated {
                guard let self, self.mode == .smart else { return }
                self.idleTimer = nil
                self.busyStreak = 0
                self.holdIdle(false)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        idleTimer = timer
    }
}
