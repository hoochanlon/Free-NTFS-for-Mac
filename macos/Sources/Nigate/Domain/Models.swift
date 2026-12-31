import Foundation
import NigateFSKitCore

enum AppTab: String, Codable, CaseIterable, Sendable {
    case dependencies, devices, help, settings
    case skins
}

enum TrayMainWindowBehavior: String, Codable, Sendable, CaseIterable {
    case openDevices
    case rememberLastTab
}

enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case system, zhCN = "zh-CN", zhTW = "zh-TW", ja, ko, en, de, ru, uk
    case esMX = "es-MX", ptBR = "pt-BR", fr
}

enum SleepMode: String, Sendable {
    case off, always, smart
}

enum ProtectInteractionMode: String, Codable, Sendable, CaseIterable {
    case longPress
    case swipe
}

struct Capacity: Sendable, Equatable {
    var total: Int64
    var used: Int64
    var available: Int64

    /// 进度条告警：80% 起注意，90% 起危险。低于 80% 保持默认。
    enum FillLevel: Equatable, Sendable {
        case normal, warning, critical
    }

    var fillLevel: FillLevel {
        guard total > 0, used > 0 else { return .normal }
        if used * 10 >= total * 9 { return .critical }
        if used * 5 >= total * 4 { return .warning }
        return .normal
    }

    /// 与进度条同一口径。不足 1% 但不为 0 时不显示成 0%，避免细条和「使用率 0%」矛盾。
    var usedPercentLabel: String {
        guard total > 0 else { return "0%" }
        let ratio = min(1, max(0, Double(used) / Double(total)))
        let percent = Int((ratio * 100).rounded())
        if percent == 0, used > 0 { return "<1%" }
        return "\(percent)%"
    }
}

struct FormatIdentity: Sendable, Equatable {
    var deviceIdentifier: String
    var partitionOffset: UInt64
    var diskSize: UInt64
    var partitionType: String
    var volumeName: String
    var protocolName: String
}

struct NTFSDevice: Sendable, Equatable, Identifiable {
    var disk: String
    var devicePath: String
    var volume: String
    var volumeName: String
    var volumeUuid: String?
    var partitionUuid: String? = nil
    var formatIdentity: FormatIdentity? = nil
    var isReadOnly: Bool
    var options: String
    var isMounted: Bool
    var isUnmounted: Bool
    var canFormat: Bool
    var capacity: Capacity?
    /// 系统报告的整盘字节数，可能还包含未列出的分区和未分配空间。
    var wholeDiskBytes: Int64? = nil
    /// 分区表中的大小独立于挂载状态，不能据此推断已用或可用空间。
    var partitionBytes: Int64? = nil
    /// 同盘数据分区清单。确认框和混合提示用，不把非 NTFS 做成可操作卡片。
    var diskLayout: WholeDiskLayout? = nil
    /// 整盘 IOMedia 实例只在本次连接内有效；不能代替卷 UUID 或用于持久化偏好。
    var mediaID: UInt64? = nil

    /// 列表身份跟分区走，不跟后到的 UUID 走，避免只读↔读写时卡片被拆掉再插一次。
    var id: String { devicePath }
    /// MBR NTFS 常常没有 Volume UUID。空字符串不能当身份，否则两块「新加卷」会撞成同一条已尝试记录。
    var identity: String {
        if let volumeUuid, !volumeUuid.isEmpty { return volumeUuid }
        if let partitionUuid, !partitionUuid.isEmpty { return partitionUuid }
        return disk
    }
    var parentDisk: String { DiskSafety.parentDiskId(disk) }
    var hasStableFormatIdentity: Bool {
        volumeUuid?.isEmpty == false || partitionUuid?.isEmpty == false || formatIdentity != nil
    }

    /// 挂载表同一分区可能打出两行，diskutil 也可能再给一个节点。
    /// 路径、盘号或 UUID 对上才是同一卷。挂载点相同但 diskNsM 不同，只是卷标撞车。
    func sameMount(as other: NTFSDevice) -> Bool {
        if devicePath == other.devicePath || disk == other.disk { return true }
        if let volumeUuid, !volumeUuid.isEmpty, volumeUuid == other.volumeUuid { return true }
        if let partitionUuid, !partitionUuid.isEmpty, partitionUuid == other.partitionUuid { return true }
        if !volume.isEmpty, volume == other.volume, !isDistinctPartition(from: other) {
            return true
        }
        return false
    }

    /// 两个不同的可挂载节点，即使都叫「新加卷」也不是同一张卡。
    func isDistinctPartition(from other: NTFSDevice) -> Bool {
        DiskSafety.isMountableNode(devicePath)
            && DiskSafety.isMountableNode(other.devicePath)
            && devicePath != other.devicePath
    }
    var isReadWrite: Bool { isMounted && !isReadOnly && !isUnmounted }
    var needsMount: Bool { isUnmounted || !isMounted }
}

struct DependencyStatus: Sendable, Equatable {
    var swift: Bool = false
    var brew: Bool = false
    var macfuse: Bool = false
    var ntfs3g: Bool = false
    var ntfs3gPath: String? = nil
    var macosVersion: Bool = false
    var macosVersionString: String = ""
    /// 系统版本是否达到 FSKit 门槛（≥15.4）
    var fsKitSupported: Bool = false
    /// 扩展已安装且已启用（控制面可挂载）
    var fsKitControlPlaneAvailable: Bool = false
    var fsKitExtensionInstalled: Bool = false
    var fsKitExtensionEnabled: Bool = false
    var fsKitDiagnostic: NigateFSKitControlPlaneDiagnostic? = nil
    var fswatch: Bool = false
    /// 还没测完。默认 false 不能当缺失，否则启动首页会先刷红。
    var isProbed: Bool = false

    var missingCore: Bool {
        guard isProbed else { return false }
        return !macosVersion || !macfuse || !ntfs3g
    }
}

enum MountAuthorizationMode: String, Codable, Sendable {
    case password, system
}

enum PasswordRetention: String, Codable, CaseIterable, Sendable {
    case session, permanent

    static func available(isFresh: Bool) -> [Self] {
        allCases.filter { !isFresh || $0 != .permanent }
    }
}

struct AppSettings: Codable, Sendable, Equatable {
    var authorizationMode: MountAuthorizationMode = .password
    var keepAuthorization = true
    var passwordRetention: PasswordRetention = .session
    var rememberPassword = true
    var startupTab: AppTab = .dependencies {
        didSet {
            // 皮肤页只参与当前窗口导航，不替换启动偏好。
            if startupTab == .skins { startupTab = oldValue }
        }
    }
    var trayMainWindowBehavior: TrayMainWindowBehavior = .openDevices
    var language: AppLanguage = .system
    var autoStart: Bool = false
    var preventSleep: Bool = true
    var keepAwake: Bool = false
    var restoreStatusLock: Bool = false
    var protectInteractionMode: ProtectInteractionMode = .swipe
    var manuallyReadOnlyDevices: [String] = []
    var mountBackend: NigateMountBackend = .ntfs3gCompatibility
    var themeIsLight: Bool = true
    var confirmBatchActions: Bool = true
    var confirmEject: Bool = true
    var trayActivityPulse: Bool = true
    var trayOperationRing: Bool = true
    var dynamicIslandHints: Bool = true
    var dynamicIslandCancellationHints: Bool = false
    /// 托盘列表区上次拖出的高度。nil 表示还没用过自定义高度。
    var trayListHeight: Double? = nil
    /// 只记手动调整过的显示顺序；旧配置和首次启动沿用扫描顺序。
    var deviceCardOrder: [String]? = nil
    var liteSkinsUnlocked = false
    /// nil 表示使用原皮肤。
    var skinID: String? = nil
    /// 自定义图片与视频共用同一顺序；nil 表示沿用文件列表顺序。
    var customSkinOrder: [String]? = nil

    enum CodingKeys: String, CodingKey {
        case authorizationMode, keepAuthorization
        case passwordRetention, rememberPassword, startupTab, trayMainWindowBehavior, language, autoStart
        case preventSleep, keepAwake, restoreStatusLock, protectInteractionMode
        case manuallyReadOnlyDevices, mountBackend, themeIsLight, confirmBatchActions, confirmEject
        // 沿用旧版配置键，让新旧版本都能读取用户的选择。
        case trayActivityPulse = "trayTransferPulse"
        case trayOperationRing, dynamicIslandHints, dynamicIslandCancellationHints
        case trayListHeight, deviceCardOrder, liteSkinsUnlocked, skinID, customSkinOrder
    }

    func orderedCustomSkinIDs(_ ids: [String]) -> [String] {
        // 已保存的顺序优先，再按传入顺序补齐；每个现有 ID 只取一次。
        let candidates = (customSkinOrder ?? []) + ids
        var remaining = Set(ids)
        return candidates.filter { remaining.remove($0) != nil }
    }

    var sleepMode: SleepMode {
        if keepAwake { return .always }
        if preventSleep { return .smart }
        return .off
    }

    mutating func applySleepMode(_ mode: SleepMode) {
        keepAwake = mode == .always
        preventSleep = mode == .smart
    }
}

enum DeviceAction: String, Sendable {
    case mount, unmount, restore, repair, rename, format, eject

    var affectsWholeDisk: Bool { self == .eject || self == .format }

    func busyKey(for device: NTFSDevice) -> String {
        affectsWholeDisk ? device.parentDisk : device.devicePath
    }
}

/// 弹窗展示的范围和确认后允许执行的范围必须一致。
struct DeviceBatch {
    let action: DeviceAction
    let targets: [NTFSDevice]

    init?(_ action: DeviceAction, devices: [NTFSDevice]) {
        self.action = action
        switch action {
        case .mount: targets = devices.filter { $0.isReadOnly || $0.needsMount }
        case .restore: targets = devices.filter(\.isReadWrite)
        case .unmount: targets = devices.filter { !$0.needsMount }
        case .eject: targets = devices
        default: return nil
        }
        if targets.isEmpty { return nil }
    }

    func requiresConfirmation(enabled: Bool) -> Bool {
        // 只统计本次操作涉及的磁盘，同一磁盘的多个分区算一台设备。
        enabled && Set(targets.map(\.parentDisk)).count > 1
    }

    func validatedTargets(in devices: [NTFSDevice]) -> [NTFSDevice]? {
        guard let current = DeviceBatch(action, devices: devices),
              current.targets.count == targets.count else { return nil }
        // 忽略扫描顺序和容量刷新，但不能把同一盘号上新接入的卷当作已确认的卷。
        for target in targets {
            guard let live = current.targets.first(where: { $0.devicePath == target.devicePath }),
                  live.mediaID == target.mediaID,
                  live.volumeUuid == target.volumeUuid, live.partitionUuid == target.partitionUuid,
                  live.formatIdentity == target.formatIdentity, live.volumeName == target.volumeName,
                  live.needsMount == target.needsMount, live.isReadOnly == target.isReadOnly else { return nil }
        }
        // diskutil eject 会推出整盘。先复核确认范围内的所有分区，再为每块盘执行一次。
        guard action == .eject else { return current.targets }
        var seen = Set<String>()
        return current.targets.filter { seen.insert($0.parentDisk).inserted }
    }
}

struct AppAlert: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var message: String
    var kind: Kind = .info
    var volume: String?
    var symbol: String?
    var hints: [Hint] = []
    var snippet: Snippet?

    enum Kind { case info, warning, error }

    // 仅展示应用明确提供的命令或路径，不从错误输出或译文中猜测可复制内容。
    enum Snippet: Equatable {
        case command(String), path(String)

        var text: String {
            switch self {
            case .command(let value), .path(let value): value
            }
        }
    }

    enum Hint: String {
        case closeApps, permissions, windows

        var symbol: String {
            switch self {
            case .closeApps: "macwindow"
            case .permissions: "lock.shield"
            case .windows: "power"
            }
        }

        var text: String { L10n.t("messages.mountTimeout.\(rawValue)") }
    }
}

let appId = "io.hoochanlon.github"
let githubReleases = "https://github.com/hoochanlon/Free-NTFS-for-Mac/releases"
let githubRepo = "https://github.com/hoochanlon/Free-NTFS-for-Mac"
let nigateWebsite = "https://hoochanlon.github.io/Free-NTFS-for-Mac/"
let authorBlog = "https://hoochanlon.github.io"
let authorEmail = "hoochanlon@outlook.com"
