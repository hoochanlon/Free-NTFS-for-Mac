import Foundation

/// 已挂载卷的实时活动。删除主要改元数据，iostat 吞吐经常达不到活动阈值。
enum DiskActivityKind: Equatable, Sendable {
    case idle
    /// 包括整盘 I/O 和文件复制，不代表卷可写。
    case generalActivity
    case deleting
}

enum DiskActivity {
    /// 约 256KB。过高会漏掉普通文件删除；过低会把 Spotlight 抖动当作卷活动。
    static let threshold: Int64 = 256_000
    /// 占用停变后灯还要亮一会儿，否则一次删除只闪一下。
    static let hold: TimeInterval = 2.5

    static func kind(previous: Capacity?, next: Capacity) -> DiskActivityKind {
        guard let previous else { return .idle }
        let delta = next.used - previous.used
        if delta <= -threshold { return .deleting }
        if delta >= threshold { return .generalActivity }
        return .idle
    }

    /// 多块盘同时活动时，删除优先于普通活动。
    static func merge(_ kinds: [DiskActivityKind]) -> DiskActivityKind {
        if kinds.contains(.deleting) { return .deleting }
        if kinds.contains(.generalActivity) { return .generalActivity }
        return .idle
    }
}

/// 按卷记住最近的普通活动和删除活动，到期后回到空闲。
struct DiskActivityTracker: Equatable {
    private var generalActivityUntil: [String: Date] = [:]
    private var deletingUntil: [String: Date] = [:]

    mutating func note(_ kind: DiskActivityKind, for devicePath: String, at now: Date = Date()) {
        guard kind != .idle else { return }
        let until = now.addingTimeInterval(DiskActivity.hold)
        switch kind {
        case .idle: break
        case .generalActivity:
            // 复制覆盖会先卸旧名再写新名；后到的写入把同卷上的删除灯收掉。
            generalActivityUntil[devicePath] = until
            deletingUntil.removeValue(forKey: devicePath)
        case .deleting:
            // 复制进行中的临时文件消失不覆盖绿灯；真删除仍由文件监视器在空闲时上报。
            if let busy = generalActivityUntil[devicePath], busy > now { return }
            deletingUntil[devicePath] = until
            generalActivityUntil.removeValue(forKey: devicePath)
        }
    }

    mutating func drop(devicePath: String) {
        generalActivityUntil.removeValue(forKey: devicePath)
        deletingUntil.removeValue(forKey: devicePath)
    }

    mutating func keepMounted(_ paths: Set<String>) {
        generalActivityUntil = generalActivityUntil.filter { paths.contains($0.key) }
        deletingUntil = deletingUntil.filter { paths.contains($0.key) }
    }

    func kind(for devicePath: String, at now: Date = Date()) -> DiskActivityKind {
        if let until = deletingUntil[devicePath], until > now { return .deleting }
        if let until = generalActivityUntil[devicePath], until > now { return .generalActivity }
        return .idle
    }

    func fleetKind(at now: Date = Date(), ioBusy: Bool) -> DiskActivityKind {
        let deleting = deletingUntil.values.contains { $0 > now }
        if deleting { return .deleting }
        let generalActivity = generalActivityUntil.values.contains { $0 > now }
        if generalActivity || ioBusy { return .generalActivity }
        return .idle
    }

    func nextExpiry(at now: Date = Date()) -> Date? {
        (Array(generalActivityUntil.values) + Array(deletingUntil.values))
            .filter { $0 > now }
            .min()
    }
}
