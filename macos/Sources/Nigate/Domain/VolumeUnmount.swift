import Foundation

/// 卸挂载点的策略，不含 I/O。
///
/// macOS 15+ / 27 上 Disk Arbitration 管着的卷，`sudo umount` 常直接 EPERM；
/// 真正能卸掉的是 `diskutil unmount`（走 diskarbitrationd）。
/// 顺序：先不提权的 diskutil → 提权 diskutil → 最后才 umount。
enum VolumeUnmount {
    enum Channel: Equatable {
        case diskutil
        case umount
    }

    struct Attempt: Equatable {
        var channel: Channel
        var path: String
        var privileged: Bool

        var argv: [String] {
            switch channel {
            case .diskutil: ["diskutil", "unmount", "force", path]
            case .umount: ["umount", "-f", path]
            }
        }

        var executable: String {
            switch channel {
            case .diskutil: "/usr/sbin/diskutil"
            case .umount: "/sbin/umount"
            }
        }

        var arguments: [String] {
            Array(argv.dropFirst())
        }
    }

    enum Issue: Equatable {
        case notPermitted
        case busy
        case alreadyUnmounted
        case other
    }

    /// 设备节点优先，再跟安全挂载点；重复路径只保留一次。
    static func paths(devicePath: String, mountPoints: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        func add(_ path: String) {
            guard seen.insert(path).inserted else { return }
            result.append(path)
        }
        if DiskSafety.isMountableNode(devicePath) {
            add(devicePath)
        }
        for point in mountPoints where DiskSafety.isSafeMountPoint(point) {
            add(point)
        }
        return result
    }

    static func attempts(devicePath: String, mountPoints: [String]) -> [Attempt] {
        let targets = paths(devicePath: devicePath, mountPoints: mountPoints)
        var list: [Attempt] = []
        for path in targets {
            list.append(Attempt(channel: .diskutil, path: path, privileged: false))
        }
        for path in targets {
            list.append(Attempt(channel: .diskutil, path: path, privileged: true))
        }
        for path in targets {
            list.append(Attempt(channel: .umount, path: path, privileged: true))
        }
        return list
    }

    static func classify(_ message: String) -> Issue {
        let n = message.lowercased()
        if n.contains("already unmounted")
            || n.contains("not currently mounted")
            || n.contains("not mounted")
            || n.contains("未挂载")
            || n.contains("未掛載") {
            return .alreadyUnmounted
        }
        if n.contains("operation not permitted")
            || n.contains("not permitted")
            || n.contains("eperm")
            || n.contains("操作不允许")
            || n.contains("操作不允許") {
            return .notPermitted
        }
        if n.contains("resource busy") || n.contains("busy") {
            return .busy
        }
        return .other
    }

    static func finishError(sawNotPermitted: Bool, lastError: Error?, fallback: String) -> Error {
        if sawNotPermitted {
            return AppError.unmountNotPermitted
        }
        return lastError ?? AppError.failed(fallback)
    }
}
