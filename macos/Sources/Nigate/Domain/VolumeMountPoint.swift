import Foundation

/// 同名 NTFS 卷不能都挂到 `/Volumes/新加卷`。按 Finder 习惯让出 `新加卷 1`、`新加卷 2`。
enum VolumeMountPoint {
    static func allocate(
        name: String,
        disk: String,
        preferred: String?,
        occupied: Set<String>
    ) -> String {
        allocate(
            name: name, disk: disk, preferred: preferred, occupied: occupied,
            pathExists: FileManager.default.fileExists(atPath:)
        )
    }

    private static func allocate(
        name: String,
        disk: String,
        preferred: String?,
        occupied: Set<String>,
        pathExists: (String) -> Bool
    ) -> String {
        func available(_ path: String) -> Bool {
            !occupied.contains(path) && DiskSafety.isSafeMountPoint(path) && !pathExists(path)
        }

        if let preferred, available(preferred) { return preferred }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseName = trimmed.isEmpty ? "Untitled" : DiskSafety.sanitizeVolumeName(trimmed)
        let base = "/Volumes/\(baseName)"
        if available(base) { return base }

        // 只为已分配的标准 Untitled 序号续号，其他卷标末尾的数字仍属于卷名。
        var stem = base
        var index = 0
        if trimmed.hasPrefix("Untitled "),
           let number = Int(trimmed.dropFirst("Untitled ".count)),
           number > 0, trimmed == "Untitled \(number)" {
            stem = "/Volumes/Untitled"
            index = number
        }
        for _ in 1...99 {
            guard index < Int.max else { break }
            index += 1
            let candidate = "\(stem) \(index)"
            if available(candidate) { return candidate }
        }
        let fallback = "/Volumes/\(DiskSafety.sanitizeVolumeName("\(baseName)-\(disk)"))"
        // 无可用路径时交由调用方的 isSafeMountPoint 检查拒绝挂载。
        return available(fallback) ? fallback : ""
    }

    static func allocate(for device: NTFSDevice, mounts: [MountedVolume]) -> String {
        allocate(for: device, mounts: mounts, pathExists: FileManager.default.fileExists(atPath:))
    }

    static func allocate(
        for device: NTFSDevice,
        mounts: [MountedVolume],
        pathExists: (String) -> Bool
    ) -> String {
        let preferred = device.volume.isEmpty ? nil : device.volume
        // 只有挂载表确认属于本设备的原挂载点才可复用；未挂载的同名目录也要避让。
        let ownsPreferred = mounts.contains {
            $0.devicePath == device.devicePath && $0.mountPoint == preferred
        }
        return allocate(
            name: device.volumeName,
            disk: device.disk,
            preferred: preferred,
            occupied: occupied(from: mounts, excludingDevicePath: device.devicePath),
            pathExists: { path in !(ownsPreferred && path == preferred) && pathExists(path) }
        )
    }

    static func occupied(from mounts: [MountedVolume], excludingDevicePath: String) -> Set<String> {
        Set(mounts.compactMap { $0.devicePath == excludingDevicePath ? nil : $0.mountPoint })
    }

    /// Finder / macFUSE 显示名跟挂载点走，避免两块「新加卷」在桌面上撞成同一个名字。
    static func fuseVolumeName(fromMountPoint path: String) -> String {
        let raw = path.hasPrefix("/Volumes/") && path.count > "/Volumes/".count
            ? String(path.dropFirst("/Volumes/".count))
            : path
        let cleaned = DiskSafety.sanitizeVolumeName(raw)
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: "=", with: " ")
        return cleaned.isEmpty ? "NTFS" : cleaned
    }
}
