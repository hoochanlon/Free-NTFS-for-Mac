import Foundation

/// 只用于补充混合盘的格式标签，不作为挂载或格式化依据。
enum LinuxFilesystemSignature {
    // Btrfs 主超级块从 64 KiB 开始；一次读取覆盖它和其他格式的超级块。
    static let headerSize = 64 * 1024 + 4096

    static func identify(_ header: Data) -> String? {
        guard header.count >= headerSize else { return nil }
        return header.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> String? in
            func le32(_ offset: Int) -> UInt32 {
                UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
            }
            let xfs = bytes.prefix(4).elementsEqual("XFSB".utf8)
            let f2fs = le32(0x400) == 0xF2F52010
            let ext = bytes[0x438] == 0x53 && bytes[0x439] == 0xEF
            let btrfs = bytes[0x10040..<0x10048].elementsEqual("_BHRfS_M".utf8)

            // 重新格式化可能留下旧签名。冲突时保留系统的通用标识。
            guard [xfs, f2fs, ext, btrfs].filter({ $0 }).count == 1,
                  !bytes[3..<11].elementsEqual("NTFS    ".utf8),
                  !bytes[3..<11].elementsEqual("EXFAT   ".utf8),
                  !bytes.prefix(6).elementsEqual([0x4C, 0x55, 0x4B, 0x53, 0xBA, 0xBE]) else { return nil }
            if xfs {
                let blockSize = le32(4).byteSwapped
                guard (512...65536).contains(blockSize), blockSize.nonzeroBitCount == 1 else { return nil }
                return "XFS"
            }
            if f2fs {
                guard (12...16).contains(le32(0x410)) else { return nil }
                return "F2FS"
            }
            if btrfs {
                // 超级块内的 bytenr 必须指向主副本所在位置。
                guard le32(0x10030) == 0x10000, le32(0x10034) == 0 else { return nil }
                return "btrfs"
            }
            // ext2/3/4 共用魔数。先校验 inode 数、块尺寸和每组块数，再看特性位。
            guard le32(0x400) > 0, le32(0x418) <= 6, le32(0x420) > 0 else { return nil }
            let compat = le32(0x45C)
            let incompat = le32(0x460)
            let readOnly = le32(0x464)
            guard incompat & 0x08 == 0 else { return nil } // 外置日志设备
            // extents、64bit、flex_bg，或 huge_file、gdt_csum、dir_nlink、extra_isize、metadata_csum。
            if incompat & 0x2C0 != 0 || readOnly & 0x478 != 0 { return "ext4" }
            guard incompat & ~0x1F == 0, readOnly & ~0x07 == 0 else { return nil }
            return compat & 0x04 != 0 ? "ext3" : "ext2"
        }
    }
}

/// `diskutil list -plist` 里的一条分区。Content 是分区表类型，不是文件系统身份。
struct DiskListPartition: Sendable, Equatable {
    var disk: String
    var content: String
    var volumeName: String
    var mountPoint: String
}

/// 整盘上的一块可挂载数据分区。主列表仍然只放 NTFS；确认框和混合提示读这里。
struct DiskDataPartition: Sendable, Equatable {
    var disk: String
    var name: String
    var filesystem: String
    var isNTFS: Bool
    var isMounted: Bool

    var displayName: String {
        let trimmed = name.split(whereSeparator: \.isNewline).joined(separator: " ")
        return trimmed.isEmpty ? disk : trimmed
    }

    var filesystemLabel: String {
        filesystem == "unknown" ? L10n.t("devices.filesystemUnknown") : filesystem
    }

    /// 系统只给出 Linux 分区类型时，用超级块补全具体格式；冲突或认不出就标未知。
    func refiningFilesystem(readHeader: (String) -> Data?) -> DiskDataPartition {
        guard !isNTFS, filesystem == "unknown" || filesystem == "Linux" else { return self }
        // 读不到分区头时保留系统标识；读到了却对不上签名，才改成未知。
        guard let header = readHeader(disk) else { return self }
        var next = self
        next.filesystem = LinuxFilesystemSignature.identify(header) ?? "unknown"
        return next
    }

    func confirmationRow() -> String {
        let label = displayName
        return label == disk
            ? "• \(disk) · \(filesystemLabel)"
            : "• \(label) (\(disk) · \(filesystemLabel))"
    }

    static func ntfs(_ device: NTFSDevice) -> DiskDataPartition {
        DiskDataPartition(
            disk: device.disk,
            name: device.volumeName,
            filesystem: "NTFS",
            isNTFS: true,
            isMounted: device.isMounted && !device.isUnmounted
        )
    }

    static func fromMount(_ mounted: MountedVolume) -> DiskDataPartition? {
        guard let filesystem = DiskSafety.volumeFilesystem(fromMountDriver: mounted.driver),
              filesystem != "NTFS" else { return nil }
        return DiskDataPartition(
            disk: mounted.disk,
            name: mounted.volumeName,
            filesystem: filesystem,
            isNTFS: false,
            isMounted: true
        )
    }

    static func fromInfo(_ info: String, disk: String) -> DiskDataPartition? {
        guard !info.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let identifier = DiskSafety.field(info, "Device Identifier") ?? disk
        if DiskSafety.isWholeDisk("/dev/\(identifier)"),
           DiskSafety.volumeFilesystem(fromInfo: info) == nil {
            return nil
        }
        let partitionType = DiskSafety.field(info, "Partition Type") ?? ""
        if DiskSafety.isAuxiliaryPartitionContent(partitionType) { return nil }
        if DiskSafety.isNTFSVolumeInfo(info) || DiskSafety.isNTFSFilesystem(info) { return nil }
        let filesystem = DiskSafety.volumeFilesystem(fromInfo: info)
            ?? DiskSafety.volumeFilesystem(fromPartitionContent: partitionType)
            ?? "unknown"
        let nameField = DiskSafety.field(info, "Volume Name") ?? ""
        let name = DiskSafety.isPlaceholderVolumeName(nameField) ? identifier : nameField
        let mount = DiskSafety.field(info, "Mount Point") ?? ""
        return DiskDataPartition(
            disk: identifier,
            name: name,
            filesystem: filesystem,
            isNTFS: false,
            isMounted: DiskSafety.isSafeMountPoint(mount)
        )
    }
}

/// 一块物理盘上的数据分区清单。不把 EFI / MSR 算进混合。
struct WholeDiskLayout: Sendable, Equatable {
    var disk: String
    var partitions: [DiskDataPartition]

    var isMixed: Bool { partitions.contains { !$0.isNTFS } }
    var nonNTFS: [DiskDataPartition] { partitions.filter { !$0.isNTFS } }

    var neighborFilesystemLabels: [String] {
        var seen = Set<String>()
        return nonNTFS.compactMap { part in
            let label = part.filesystemLabel
            return seen.insert(label).inserted ? label : nil
        }
    }

    var mixedHint: String? {
        guard isMixed else { return nil }
        return L10n.t("devices.mixedDiskHint", [
            "filesystems": neighborFilesystemLabels.joined(separator: " · ")
        ])
    }

    static func build(
        disk: String,
        entries: [DiskListPartition],
        ntfs: [NTFSDevice],
        neighbors: [DiskDataPartition]
    ) -> WholeDiskLayout {
        let volumes = ntfs.filter { $0.parentDisk == disk }
        let ntfsByDisk = Dictionary(volumes.map { ($0.disk, $0) }, uniquingKeysWith: { first, _ in first })
        let neighborByDisk = Dictionary(
            neighbors.filter { DiskSafety.parentDiskId($0.disk) == disk }.map { ($0.disk, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var ordered: [DiskDataPartition] = []
        var seen = Set<String>()

        func append(_ part: DiskDataPartition) {
            guard seen.insert(part.disk).inserted else { return }
            ordered.append(part)
        }

        for entry in entries {
            if let volume = ntfsByDisk[entry.disk] {
                append(.ntfs(volume))
                continue
            }
            if DiskSafety.isAuxiliaryPartitionContent(entry.content) { continue }
            if let neighbor = neighborByDisk[entry.disk] {
                append(neighbor)
                continue
            }
            if entry.content.isEmpty { continue }
            let filesystem = DiskSafety.volumeFilesystem(fromPartitionContent: entry.content) ?? "unknown"
            let name = DiskSafety.isPlaceholderVolumeName(entry.volumeName) || entry.volumeName.isEmpty
                ? entry.disk
                : entry.volumeName
            append(
                DiskDataPartition(
                    disk: entry.disk,
                    name: name,
                    filesystem: filesystem,
                    isNTFS: false,
                    isMounted: DiskSafety.isSafeMountPoint(entry.mountPoint)
                )
            )
        }
        for volume in volumes { append(.ntfs(volume)) }
        for neighbor in neighbors where DiskSafety.parentDiskId(neighbor.disk) == disk {
            append(neighbor)
        }
        return WholeDiskLayout(disk: disk, partitions: ordered)
    }

    func refining(readHeader: (String) -> Data?) -> WholeDiskLayout {
        guard partitions.contains(where: { !$0.isNTFS && ($0.filesystem == "unknown" || $0.filesystem == "Linux") }) else {
            return self
        }
        return WholeDiskLayout(disk: disk, partitions: partitions.map { $0.refiningFilesystem(readHeader: readHeader) })
    }
}
