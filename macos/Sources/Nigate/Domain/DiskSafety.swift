import Foundation
import Darwin

enum DiskSafety {
    static func isPartition(_ path: String) -> Bool {
        path.range(of: #"^/dev/disk\d+s\d+$"#, options: .regularExpression) != nil
    }

    static func isWholeDisk(_ path: String) -> Bool {
        path.range(of: #"^/dev/disk\d+$"#, options: .regularExpression) != nil
    }

    /// 可挂载节点：普通 `diskNsM`，或无分区表、文件系统直接落在整盘上的 U 盘。
    static func isMountableNode(_ path: String) -> Bool {
        isPartition(path) || isWholeDisk(path)
    }

    /// 物理节点是否还在。U 盘猛拔后 `/dev/disk*` 会立刻消失，
    /// 但 `/sbin/mount` 与 FUSE 标记可能仍残留；不能靠 diskutil 超时才发现。
    static func deviceNodePresent(_ path: String) -> Bool {
        guard isMountableNode(path) else { return false }
        var info = stat()
        return stat(path, &info) == 0
    }

    /// DiskArbitration 消失事件的 BSD 名（`disk4` / `disk4s2`）是否覆盖这张卡。
    /// 整盘消失摘同盘全部；分区消失只摘该分区，隔壁 Ventoy 等分区不动。
    static func isRemovedByDisappearance(deviceDisk: String, disappearedBSDName: String) -> Bool {
        let gone = disappearedBSDName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !gone.isEmpty else { return false }
        let disk = deviceDisk.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/dev/", with: "")
        guard !disk.isEmpty else { return false }
        if disk == gone { return true }
        if isWholeDisk("/dev/\(gone)") {
            return parentDiskId(disk) == gone
        }
        return false
    }

    static func mountMarkerPath(disk: String) -> String {
        let id = disk.replacingOccurrences(of: "/dev/", with: "")
        return "/tmp/ntfs_mounted_\(id)"
    }

    static func clearMountMarker(disk: String) {
        try? FileManager.default.removeItem(atPath: mountMarkerPath(disk: disk))
    }

    /// `diskutil list` 里文件系统直接标在整盘 identifier 上。分区方案行不能当成卷。
    static func wholeDiskVolumeIdentifier(inListRow line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.range(
            of: #"\b(Windows_NTFS|x?NTFS)\b"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil else { return nil }
        guard trimmed.range(
            of: #"partition[_\s-]?scheme"#,
            options: [.regularExpression, .caseInsensitive]
        ) == nil else { return nil }
        guard trimmed.range(of: #"\bdisk\d+s\d+$"#, options: .regularExpression) == nil,
              let match = trimmed.range(of: #"\bdisk\d+$"#, options: .regularExpression) else {
            return nil
        }
        return String(trimmed[match])
    }

    private static let ntfsListProbeTypes = [
        "Microsoft Basic Data",
        "Windows_NTFS",
        "xNTFS",
        "NTFS",
        "0x07"
    ]

    /// `diskutil list` 的 TYPE 只决定要不要打 info，不是文件系统身份。
    /// `Windows_NTFS` / `Microsoft Basic Data` 可能实际是 ExFAT，仍须探测；
    /// APFS / EFI / 明确的 FAT、ExFAT 不必问。
    static func isNTFSListProbeRow(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let prefix = trimmed.range(of: #"^\d+:\s+"#, options: .regularExpression) else { return false }
        let rest = trimmed[prefix.upperBound...]
        return ntfsListProbeTypes.contains { type in
            guard rest.count >= type.count else { return false }
            let end = rest.index(rest.startIndex, offsetBy: type.count)
            guard String(rest[..<end]).caseInsensitiveCompare(type) == .orderedSame else { return false }
            return end == rest.endIndex || rest[end].isWhitespace
        }
    }

    /// 从 `diskutil list` 抽出值得打 info 的节点。已挂载卷不在这里处理。
    static func listProbeIdentifiers(from listOutput: String) -> [String] {
        var identifiers: [String] = []
        var seen = Set<String>()
        var currentDisk = ""
        for rawLine in listOutput.split(whereSeparator: \.isNewline).map(String.init) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if let match = line.range(of: #"^/dev/(disk\d+)"#, options: .regularExpression) {
                currentDisk = String(line[match]).replacingOccurrences(of: "/dev/", with: "")
                continue
            }
            guard !currentDisk.isEmpty else { continue }
            let identifier: String
            if let part = line.range(of: #"\bdisk\d+s\d+$"#, options: .regularExpression) {
                guard isNTFSListProbeRow(line) else { continue }
                identifier = String(line[part])
            } else if let whole = wholeDiskVolumeIdentifier(inListRow: line), whole == currentDisk {
                identifier = whole
            } else {
                continue
            }
            guard seen.insert(identifier).inserted else { continue }
            identifiers.append(identifier)
        }
        return identifiers
    }

    static func isNTFSFilesystem(_ description: String) -> Bool {
        let patterns = [
            #"(?im)^\s*(?:File System Personality|File System Type|Type \(Bundle\)|Format|格式):\s*(?:(?:xntfs|ntfs(?:-[\w-]+)?)(?:\s+\(macfuse\))?|(?:Unknown|未知)\s+\((?:xntfs|ntfs(?:-[\w-]+)?)\))\s*$"#,
            #"(?im)^\s*\d+:\s*(?:xntfs|ntfs(?:-[\w-]+)?)\b"#,
            #"(?im)^/dev/disk\d+(?:s\d+)?\s+on\s+/Volumes/.*\s+\((?:xntfs|ntfs(?:-[\w-]+)?)\b[^)]*\)\s*$"#
        ]
        return patterns.contains { pattern in
            description.range(of: pattern, options: .regularExpression) != nil
        }
    }

    /// diskutil 卷身份：只读取实际文件系统字段，不能用分区类型推断。
    /// `Microsoft Basic Data` / `Windows_NTFS` 只描述分区表类型，不能证明卷内是 NTFS。
    static func isNTFSVolumeInfo(_ info: String) -> Bool {
        let identityFields = [
            "File System Personality",
            "File System Type",
            "Type (Bundle)",
            "FilesystemType",
            "FilesystemName",
            "Format",
            "格式"
        ]
        for name in identityFields {
            if let value = field(info, name),
               isNTFSFilesystem("\(name): \(value)") {
                return true
            }
        }
        return isNTFSFilesystem(info)
    }

    /// 已挂载的 macfuse/ntfs-3g 是否明确识别为 NTFS 卷。
    ///
    /// 分区表类型和通用 FUSE 挂载选项都不具备文件系统身份，不能作为放行依据。
    /// 应用成功挂载后留下的标记属于可信来源，用于兼容 diskutil 无法识别 FUSE 文件系统的情况。
    static func isConfirmedNTFSFuseMount(
        _ mountOutput: String,
        deviceInfo: String,
        devicePath: String,
        mountPoint: String
    ) -> Bool {
        guard isMountableNode(devicePath),
              mountPoint.hasPrefix("/Volumes/"),
              mountPoint != "/Volumes/",
              let mounted = fuseMount(
                in: mountOutput,
                devicePath: devicePath,
                mountPoint: mountPoint
              ) else { return false }

        // 设备当前身份明确为 NTFS 时直接放行。
        if isNTFSVolumeInfo(deviceInfo) { return true }

        // FSKit / ntfs-3g 成功挂载后写入；macOS 可能把 FUSE 卷误报为 ExFAT。
        let disk = devicePath.replacingOccurrences(of: "/dev/", with: "")
        if FileManager.default.fileExists(atPath: mountMarkerPath(disk: disk)) {
            return true
        }

        // 无成功挂载标记时，diskutil 明确报告的其他文件系统仍应排除。
        if isKnownNonNTFSVolumeInfo(deviceInfo) { return false }

        // ntfs-3g 是明确的文件系统驱动身份，不是通用 FUSE 选项。
        return mounted.driver == "ntfs-3g" || mounted.driver.contains("ntfs")
    }

    static func isSameKnownDevice(_ known: NTFSDevice, devicePath: String, info: String) -> Bool {
        guard known.devicePath == devicePath,
              field(info, "Device Identifier") == known.disk,
              knownUUIDsMatch(known, info: info) else { return false }
        return true
    }

    static func isSameKnownVolume(_ known: NTFSDevice, devicePath: String, info: String) -> Bool {
        isSameKnownDevice(known, devicePath: devicePath, info: info)
            && !isKnownNonNTFSVolumeInfo(info)
    }

    static func canRetainUnmountedNTFSCandidate(_ known: NTFSDevice, devicePath: String, info: String) -> Bool {
        guard known.isUnmounted,
              isSameKnownDevice(known, devicePath: devicePath, info: info),
              [known.volumeUuid, known.partitionUuid].contains(where: { $0?.isEmpty == false }) else { return false }
        return hasMatchingUUID(known, info: info)
    }

    /// 卸载后 diskutil 可能误报 FAT。仅推出可沿用扫描器按 UUID 保留的候选卷，不能据此写盘。
    static func canEjectUnmountedCandidate(_ known: NTFSDevice, info: String) -> Bool {
        guard !known.isMounted,
              field(info, "Mounted")?.caseInsensitiveCompare("No") == .orderedSame else { return false }
        return canRetainUnmountedNTFSCandidate(known, devicePath: known.devicePath, info: info)
    }

    static func requiresUnmountedNTFSProbe(_ known: NTFSDevice, devicePath: String, info: String) -> Bool {
        known.isUnmounted
            && isSameKnownDevice(known, devicePath: devicePath, info: info)
            && !isNTFSVolumeInfo(info)
            && !isNTFSFilesystem(info)
    }

    static func knownUUIDsMatch(_ known: NTFSDevice, info: String) -> Bool {
        let actualVolumeUUID = field(info, "Volume UUID")
        let actualPartitionUUID = partitionUUID(in: info)
        if hasConflictingUUID(known.volumeUuid, actualVolumeUUID) { return false }
        if hasConflictingUUID(known.partitionUuid, actualPartitionUUID) { return false }
        return true
    }

    static func hasMatchingUUID(_ known: NTFSDevice, info: String) -> Bool {
        let actualVolumeUUID = field(info, "Volume UUID")
        let actualPartitionUUID = partitionUUID(in: info)
        return (known.volumeUuid == actualVolumeUUID && known.volumeUuid?.isEmpty == false)
            || (known.partitionUuid == actualPartitionUUID && known.partitionUuid?.isEmpty == false)
    }

    static func partitionUUID(in info: String) -> String? {
        field(info, "Disk / Partition UUID") ?? field(info, "Partition UUID")
    }

    /// UUID-less MBR NTFS volumes still expose a stable partition fingerprint in diskutil info.
    static func formatIdentity(from info: String) -> FormatIdentity? {
        func byteCount(_ label: String) -> UInt64? {
            guard let value = field(info, label),
                  let regex = try? NSRegularExpression(pattern: #"([\d,]+)\s+Bytes\b"#),
                  let match = regex.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)),
                  let range = Range(match.range(at: 1), in: value) else { return nil }
            return UInt64(value[range].replacingOccurrences(of: ",", with: ""))
        }

        guard let deviceIdentifier = field(info, "Device Identifier"),
              isPartition("/dev/\(deviceIdentifier)"),
              let partitionOffset = byteCount("Partition Offset"),
              let diskSize = byteCount("Disk Size"),
              let partitionType = field(info, "Partition Type"),
              let volumeName = field(info, "Volume Name"),
              !isPlaceholderVolumeName(volumeName),
              let protocolName = field(info, "Protocol"),
              !protocolName.isEmpty else { return nil }
        return FormatIdentity(
            deviceIdentifier: deviceIdentifier,
            partitionOffset: partitionOffset,
            diskSize: diskSize,
            partitionType: partitionType,
            volumeName: volumeName,
            protocolName: protocolName
        )
    }

    static func matchesFormatIdentity(_ expected: FormatIdentity?, info: String) -> Bool {
        guard let expected else { return false }
        return formatIdentity(from: info) == expected
    }

    static func hasMatchingFormatIdentity(_ device: NTFSDevice, info: String) -> Bool {
        if device.volumeUuid?.isEmpty == false || device.partitionUuid?.isEmpty == false {
            return hasMatchingUUID(device, info: info)
        }
        return matchesFormatIdentity(device.formatIdentity, info: info)
    }

    private static func hasConflictingUUID(_ known: String?, _ actual: String?) -> Bool {
        guard let known, !known.isEmpty, let actual, !actual.isEmpty else { return false }
        return known != actual
    }

    /// 判断 diskutil 是否已经给出明确的非 NTFS 文件系统身份。
    ///
    /// 只读取实际文件系统身份字段，刻意忽略 `Partition Type`。
    static func isKnownNonNTFSVolumeInfo(_ info: String) -> Bool {
        let identities = [
            "exfat", "msdos", "ms-dos", "fat12", "fat16", "fat32",
            "hfs", "hfs+", "apfs", "ufs", "udf", "iso9660", "cd9660",
            "ext2", "ext3", "ext4", "btrfs", "zfs"
        ]
        let fields = [
            "File System Personality",
            "File System Type",
            "Type (Bundle)",
            "FilesystemType",
            "FilesystemName",
            "Format",
            "格式"
        ]
        return fields.compactMap { field(info, $0)?.lowercased() }
            .contains { value in identities.contains { value.contains($0) } }
    }

    /// EFI / MSR / 恢复分区不算数据分区，有它们也不算混合盘。
    static func isAuxiliaryPartitionContent(_ content: String) -> Bool {
        let value = content.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !value.isEmpty else { return false }
        let exact = [
            "efi", "0xef", "0xee", "microsoft reserved",
            "apple_boot", "apple_apfs_isc", "apple_apfs_recovery",
            "apple_partition_scheme", "guid_partition_scheme", "fdisk_partition_scheme",
            "apfs container scheme", "bios boot partition", "linux swap", "linux_swap",
            "0x82", "0657fd6d-a4ab-43c4-84e5-0933c84b4f4f"
        ]
        if exact.contains(value) { return true }
        return value.contains("recovery") || value.contains("reserved")
    }

    static func volumeFilesystem(fromInfo info: String) -> String? {
        let fields = [
            "File System Personality",
            "File System Type",
            "Type (Bundle)",
            "FilesystemType",
            "FilesystemName",
            "Format",
            "格式"
        ]
        for name in fields {
            if let value = field(info, name), let filesystem = volumeFilesystem(fromToken: value) {
                return filesystem
            }
        }
        return nil
    }

    static func volumeFilesystem(fromMountDriver driver: String) -> String? {
        volumeFilesystem(fromToken: driver)
    }

    /// 分区表 TYPE / Content。`Windows_NTFS` 和 `Microsoft Basic Data` 可能是 ExFAT，不能当 NTFS。
    static func volumeFilesystem(fromPartitionContent content: String) -> String? {
        let value = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        if value.compare("Windows_NTFS", options: .caseInsensitive) == .orderedSame { return nil }
        if value.compare("Microsoft Basic Data", options: .caseInsensitive) == .orderedSame { return nil }
        if value == "0x07" { return nil }
        switch value.lowercased() {
        case "0x83", "0fc63daf-8483-4772-8e79-3d69d8477de4": return "Linux"
        default: return volumeFilesystem(fromToken: value)
        }
    }

    static func volumeFilesystem(fromToken token: String) -> String? {
        let value = token.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !value.isEmpty else { return nil }
        if value.contains("ntfs") || value == "xntfs" { return "NTFS" }
        if value.contains("exfat") { return "ExFAT" }
        if value.contains("msdos") || value.contains("ms-dos")
            || value.contains("fat12") || value.contains("fat16") || value.contains("fat32")
            || value.contains("dos_fat") {
            return "FAT"
        }
        if value.contains("apfs") { return "APFS" }
        if value.contains("hfs") { return "HFS+" }
        if value.contains("ext4") { return "ext4" }
        if value.contains("ext3") { return "ext3" }
        if value.contains("ext2") { return "ext2" }
        if value.contains("btrfs") { return "btrfs" }
        if value.contains("xfs") { return "XFS" }
        if value.contains("f2fs") { return "F2FS" }
        if value.contains("zfs") { return "ZFS" }
        if value.contains("linux") { return "Linux" }
        if isFuseDriver(token) { return nil }
        return nil
    }

    /// 从挂载表取出指定设备+挂载点的 fuse 记录；不是 fuse 则 nil。
    static func fuseMount(
        in mountOutput: String,
        devicePath: String,
        mountPoint: String
    ) -> MountedVolume? {
        MountTable.parse(mountOutput).first { volume in
            volume.devicePath == devicePath
                && volume.mountPoint == mountPoint
                && isFuseDriver(volume.driver)
        }
    }

    static func isFuseDriver(_ driver: String) -> Bool {
        let value = driver.lowercased()
        return value == "macfuse" || value == "fuse" || value == "ntfs-3g" || value.contains("fuse")
    }

    static func isMountedXNTFSFilesystem(_ mountOutput: String, devicePath: String, mountPoint: String) -> Bool {
        guard isMountableNode(devicePath),
              mountPoint.hasPrefix("/Volumes/"),
              mountPoint != "/Volumes/" else { return false }
        let device = NSRegularExpression.escapedPattern(for: devicePath)
        let volume = NSRegularExpression.escapedPattern(for: mountPoint)
        let pattern = #"(?im)^"# + device + #"[ \t]+on[ \t]+"# + volume
            + #"[ \t]+\([ \t]*xntfs(?:,[ \t]*[^)]*)?\)[ \t]*$"#
        return mountOutput.range(of: pattern, options: .regularExpression) != nil
    }

    static func parentDiskPath(_ devicePath: String) -> String {
        String(devicePath.replacingOccurrences(of: #"s\d+$"#, with: "", options: .regularExpression))
    }

    static func parentDiskId(_ diskOrPath: String) -> String {
        var id = diskOrPath.replacingOccurrences(of: "^/dev/", with: "", options: .regularExpression)
        // APFS 快照形如 disk3s3s1，需反复剥掉 sN，得到真正 whole disk id。
        while id.range(of: #"s\d+$"#, options: .regularExpression) != nil {
            id = id.replacingOccurrences(of: #"s\d+$"#, with: "", options: .regularExpression)
        }
        return id
    }

    static func partitionIndex(_ disk: String) -> String? {
        guard let match = disk.range(of: #"s(\d+)$"#, options: .regularExpression) else { return nil }
        return String(disk[match].dropFirst())
    }

    static func canFormat(fromListTags tags: String?) -> Bool {
        guard let tags else { return false }
        let normalized = tags.lowercased()
        let tokens = Set(normalized.split { !$0.isLetter && !$0.isNumber }.map(String.init))
        let blocked = ["internal", "virtual", "synthesized", "image", "unknown"]
        let negative = ["not", "non", "no", "false"]
        guard tokens.contains("external"), tokens.contains("physical") else { return false }
        guard negative.allSatisfy({ !tokens.contains($0) }) else { return false }
        return blocked.allSatisfy { !tokens.contains($0) }
    }

    static func parentDiskTags(from listOutput: String) -> [String: String] {
        var tags: [String: String] = [:]
        for line in listOutput.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            guard let match = line.range(of: #"^/dev/(disk\d+)\s*\(([^)]*)\)"#, options: .regularExpression) else { continue }
            let body = String(line[match])
            if let disk = body.split(separator: " ").first?.replacingOccurrences(of: "/dev/", with: ""),
               let open = body.firstIndex(of: "("),
               let close = body.firstIndex(of: ")") {
                tags[disk] = String(body[body.index(after: open)..<close])
            }
        }
        return tags
    }

    static func dataPartition(fromListOutput listOutput: String, parent: String) -> String? {
        guard isWholeDisk(parent),
              canFormat(fromListTags: parentDiskTags(from: listOutput)[parentDiskId(parent)]) else { return nil }
        return listOutput.split(whereSeparator: \.isNewline).map(String.init).reversed().first { line in
            guard line.range(
                of: #"\b(Microsoft Basic Data|ExFAT|Windows_NTFS|x?NTFS)\b"#,
                options: [.regularExpression, .caseInsensitive]
            ) != nil,
                  let match = line.range(of: #"disk\d+s\d+"#, options: .regularExpression) else { return false }
            return parentDiskPath("/dev/\(line[match])") == parent
        }.flatMap { line in
            guard let match = line.range(of: #"disk\d+s\d+"#, options: .regularExpression) else { return nil }
            return "/dev/\(line[match])"
        }
    }

    static func isSafeMountPoint(_ path: String) -> Bool {
        guard path.hasPrefix("/Volumes/"),
              path != "/Volumes/",
              !path.contains("\0"),
              !path.contains("//") else { return false }
        let name = String(path.dropFirst("/Volumes/".count))
        guard !name.isEmpty, !name.contains("/") else { return false }
        guard URL(fileURLWithPath: path).standardizedFileURL.path == path else { return false }
        return !containsSymlink(at: "/Volumes") && !containsSymlink(at: path)
    }

    static func sanitizeVolumeName(_ name: String) -> String {
        let cleaned = name
            .replacingOccurrences(of: #"[\\/:*?"<>|]"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty || cleaned == "." || cleaned == ".." || cleaned.rangeOfCharacter(from: .controlCharacters) != nil {
            return "NTFS"
        }
        return String(cleaned.prefix(32))
    }

    /// diskutil 在无文件系统的整盘上把 Volume Name / Mount Point 写成占位句。
    static func isPlaceholderVolumeName(_ name: String) -> Bool {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if n.isEmpty { return true }
        let lower = n.lowercased()
        if lower.hasPrefix("not applicable") { return true }
        if lower.contains("no file system") { return true }
        if n.hasPrefix("不适用") { return true }
        if n.contains("无文件系统") || n.contains("没有文件系统") { return true }
        if lower == "none" || n == "无" { return true }
        return false
    }

    static func field(_ info: String, _ name: String) -> String? {
        // 空卷名后紧跟 Mounted: Yes/No，分隔空白不能跨行。
        let pattern = #"^\h*"# + NSRegularExpression.escapedPattern(for: name) + #":\h*(\S.*)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines, .caseInsensitive]) else {
            return nil
        }
        let range = NSRange(info.startIndex..., in: info)
        guard let match = regex.firstMatch(in: info, range: range),
              let value = Range(match.range(at: 1), in: info) else { return nil }
        return String(info[value]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 是否允许整盘格式化：外接实体盘、非启动盘、非虚拟/映像。
    ///
    /// 实机注意（macOS 15+/27）：
    /// - 外接 USB 的 `diskutil info` 常**不输出** `Internal:` 字段，不能再硬性要求 Internal=No。
    /// - 启动卷可能是 APFS Snapshot（disk3s3s1），boot id 需剥多层 sN 或看 Physical Store。
    static func isExternalFormattable(parentInfo: String, bootWholeDiskId: String, parentDiskId: String) -> Bool {
        guard !parentDiskId.isEmpty,
              !bootWholeDiskId.isEmpty,
              parentDiskId != bootWholeDiskId,
              isWholeDisk("/dev/\(parentDiskId)") else { return false }
        guard let identifier = field(parentInfo, "Device Identifier"),
              DiskSafety.parentDiskId(identifier) == parentDiskId,
              field(parentInfo, "Whole")?.caseInsensitiveCompare("Yes") == .orderedSame else { return false }

        // 明确 Virtual=Yes 才拒；字段缺失不视为虚拟盘。
        if let virtual = field(parentInfo, "Virtual"),
           virtual.caseInsensitiveCompare("Yes") == .orderedSame {
            return false
        }
        // 明确 Internal=Yes 才拒；外接 USB 常无此字段。
        if let internalFlag = field(parentInfo, "Internal"),
           internalFlag.caseInsensitiveCompare("Yes") == .orderedSame {
            return false
        }

        let location = field(parentInfo, "Device Location")
        let removable = field(parentInfo, "Removable Media")
        let isExternal = location?.caseInsensitiveCompare("External") == .orderedSame
            || removable?.caseInsensitiveCompare("Removable") == .orderedSame
        guard isExternal else { return false }

        guard let protocolName = field(parentInfo, "Protocol"), !protocolName.isEmpty else { return false }
        return !protocolName.localizedCaseInsensitiveContains("disk image")
            && !protocolName.localizedCaseInsensitiveContains("synthesized")
            && !protocolName.localizedCaseInsensitiveContains("unknown")
    }

    /// 从 `diskutil info /` 解析启动盘对应的 whole-disk id（优先物理盘）。
    static func bootWholeDiskId(fromBootInfo info: String) -> String {
        let candidates = [
            field(info, "APFS Physical Store"),
            field(info, "Part of Whole"),
            field(info, "Device Identifier")
        ]
        for raw in candidates {
            let id = parentDiskId(raw ?? "")
            if !id.isEmpty { return id }
        }
        return ""
    }

    private static func containsSymlink(at path: String) -> Bool {
        var info = stat()
        guard lstat(path, &info) == 0 else { return errno != ENOENT }
        return (info.st_mode & S_IFMT) == S_IFLNK
    }
}
