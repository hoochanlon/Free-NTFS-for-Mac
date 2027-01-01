import Darwin
import Foundation
import IOKit
import os.log

enum DeviceScanner {
    private static let log = Logger(subsystem: "io.hoochanlon.github", category: "DeviceScan")

    // 只记录命令名、状态和输出长度，不写入卷名、路径或命令原文。
    enum Probe: String, Error {
        case mount
        case diskList = "diskutil list"

        func read() async throws -> ShellResult {
            do {
                switch self {
                case .mount: return try await Shell.run("/sbin/mount", timeout: 2)
                case .diskList: return try await Shell.run("/usr/sbin/diskutil", ["list"], timeout: 3)
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch AppError.timeout {
                log.error("\(rawValue, privacy: .public) timed out")
                throw self
            } catch {
                let failure = error as NSError
                log.error("\(rawValue, privacy: .public) failed: \(failure.domain, privacy: .public) code=\(failure.code)")
                throw self
            }
        }
    }

    static func validatedMounts(mount: ShellResult, list: ShellResult) throws -> [MountedVolume] {
        guard list.ok, list.stdout.contains("/dev/disk") else {
            log.error("diskutil list rejected: status=\(list.status) bytes=\(list.stdout.utf8.count)")
            throw Probe.diskList
        }
        guard let mounts = try? MountTable.snapshot(mount) else {
            log.error("mount rejected: status=\(mount.status) bytes=\(mount.stdout.utf8.count)")
            throw Probe.mount
        }
        return mounts
    }

    /// 整盘 IOMedia 在卷的卸载、重挂期间不变，物理重插后即使复用 diskN 也是新实例。
    private static func mediaID(_ parent: String) -> UInt64? {
        guard let match = IOBSDNameMatching(kIOMainPortDefault, 0, parent) else { return nil }
        let media = IOServiceGetMatchingService(kIOMainPortDefault, match)
        guard media != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(media) }
        var id: UInt64 = 0
        return IORegistryEntryGetRegistryEntryID(media, &id) == KERN_SUCCESS ? id : nil
    }

    /// 仅在当前用户有读取权限时补充格式标签，不走提权或挂载流程。
    private static func partitionHeader(_ disk: String) -> Data? {
        let path = "/dev/\(disk)"
        guard DiskSafety.isPartition(path) else { return nil }
        let fd = Darwin.open(path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { return nil }
        defer { Darwin.close(fd) }
        var header = Data(count: LinuxFilesystemSignature.headerSize)
        let count = header.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) in
            Darwin.pread(fd, buffer.baseAddress, buffer.count, 0)
        }
        return count == header.count ? header : nil
    }

    static func scan(knownDevices: [NTFSDevice] = []) async throws -> [NTFSDevice] {
        async let mountTask = Probe.mount.read()
        async let listTask = Probe.diskList.read()
        let (mount, list) = try await (mountTask, listTask)
        try Task.checkCancellation()
        // 探测失败与确实没有设备是两种结果。不能据半份快照清理标记或触发自动挂载。
        let mounts = try validatedMounts(mount: mount, list: list)
        let mountOut = mount.stdout
        let listOut = list.stdout
        let tags = DiskSafety.parentDiskTags(from: listOut)
        // 先核对连接，再决定可否沿用已知卷的信息。不能把上一次连接的 UUID 补给新盘。
        let knownParents = Set(knownDevices.map(\.parentDisk))
        var mediaIDs: [String: UInt64] = [:]
        for parent in knownParents { mediaIDs[parent] = mediaID(parent) }
        let knownDevices = knownDevices.filter { device in
            guard let old = device.mediaID, let current = mediaIDs[device.parentDisk] else { return true }
            return old == current
        }

        var devices: [NTFSDevice] = []
        var neighbors: [DiskDataPartition] = []
        var seen = Set<String>()

        // 1) 挂载表优先：已挂载事实决定列表与读写状态
        //    猛拔后 mount 行常残留，但 /dev/disk* 已没了——先丢，避免 diskutil/FUSE 标记拖住卡片。
        for mounted in mounts {
            guard DiskSafety.deviceNodePresent(mounted.devicePath) else {
                DiskSafety.clearMountMarker(disk: mounted.disk)
                continue
            }
            if let device = await deviceFromMount(mounted, mountOut: mountOut, tags: tags) {
                seen.insert(device.devicePath)
                devices.append(device)
            } else if let neighbor = DiskDataPartition.fromMount(mounted) {
                seen.insert(mounted.devicePath)
                neighbors.append(neighbor)
            }
        }

        // 2) list 只对可能是 NTFS 的 TYPE 打 info。
        //    Windows_NTFS 可能是 ExFAT，身份仍由 info 确认。APFS / EFI / 明确 FAT 不探。
        for identifier in DiskSafety.listProbeIdentifiers(from: listOut) {
            let path = "/dev/\(identifier)"
            guard DiskSafety.isMountableNode(path),
                  DiskSafety.deviceNodePresent(path),
                  !seen.contains(path) else { continue }
            let probed = await infoDevice(
                path: path,
                disk: identifier,
                tags: tags,
                knownDevice: knownDevices.first { $0.devicePath == path }
            )
            if let extra = probed.device {
                seen.insert(path)
                devices.append(extra)
            } else if let neighbor = probed.neighbor {
                seen.insert(path)
                neighbors.append(neighbor)
            }
        }

        // diskutil list can briefly omit a connected volume during unmount propagation.
        // Revalidate known devices directly; only the same confirmed volume is retained.
        // 节点已不存在 = 物理拔出，不能再 info（会卡超时）。
        for known in knownDevices where !seen.contains(known.devicePath) {
            guard DiskSafety.isMountableNode(known.devicePath),
                  DiskSafety.deviceNodePresent(known.devicePath) else {
                DiskSafety.clearMountMarker(disk: known.disk)
                continue
            }
            let probed = await infoDevice(
                path: known.devicePath,
                disk: known.disk,
                tags: tags,
                knownDevice: known
            )
            if let extra = probed.device {
                seen.insert(extra.devicePath)
                devices.append(extra)
            } else {
                DiskSafety.clearMountMarker(disk: known.disk)
                if let neighbor = probed.neighbor {
                    neighbors.append(neighbor)
                }
            }
        }

        for parent in Set(devices.map(\.parentDisk)).subtracting(knownParents) {
            mediaIDs[parent] = mediaID(parent)
        }
        var filled: [NTFSDevice] = []
        for var device in devices {
            let known = knownDevices.first { $0.devicePath == device.devicePath }
            device.mediaID = mediaIDs[device.parentDisk] ?? known?.mediaID
            if device.volumeUuid?.isEmpty != false || device.partitionUuid?.isEmpty != false || device.formatIdentity == nil {
                let scannedIdentity = await volumeIdentity(device.devicePath)
                device.volumeUuid = resolvedVolumeUUID(
                    scanned: device.volumeUuid?.isEmpty == false ? device.volumeUuid : scannedIdentity.volume,
                    known: known?.volumeUuid
                )
                device.partitionUuid = resolvedVolumeUUID(
                    scanned: device.partitionUuid?.isEmpty == false ? device.partitionUuid : scannedIdentity.partition,
                    known: known?.partitionUuid
                )
                device.formatIdentity = scannedIdentity.format ?? known?.formatIdentity
            }
            // 卷名可能确实为空，也可能刚好和设备标识符相同。不能用旧挂载名覆盖它。
            device.canFormat = DiskSafety.canFormat(fromListTags: tags[device.parentDisk])
                && device.hasStableFormatIdentity
            device.capacity = await capacity(
                volume: device.volume,
                devicePath: device.devicePath,
                previous: known?.capacity
            )
            filled.append(device)
        }
        let volumes = droppingShadowWholeDisks(collapsingDuplicates(filled)).sorted { $0.disk < $1.disk }
        return await withWholeDiskSizes(volumes, neighbors: neighbors, readHeader: partitionHeader) { disk in
            await Shell.runQuiet("/usr/sbin/diskutil", ["list", "-plist", disk], timeout: 1.5).stdout
        }
    }

    /// 同一份分区表分别提供整盘和各分区大小；整盘还包含其他文件系统和未分配空间。
    static func withWholeDiskSizes(
        _ devices: [NTFSDevice],
        neighbors: [DiskDataPartition] = [],
        readHeader: (String) -> Data? = { _ in nil },
        list: (String) async -> String
    ) async -> [NTFSDevice] {
        struct DiskList: Decodable {
            struct Entry: Decodable {
                let DeviceIdentifier: String
                let Size: Int64?
                let Content: String?
                let VolumeName: String?
                let MountPoint: String?
                let Partitions: [Entry]?

                var bytes: Int64? {
                    guard let Size, Size > 0 else { return nil }
                    return Size
                }

                var listPartition: DiskListPartition {
                    DiskListPartition(
                        disk: DeviceIdentifier,
                        content: Content ?? "",
                        volumeName: VolumeName ?? "",
                        mountPoint: MountPoint ?? ""
                    )
                }
            }
            let AllDisksAndPartitions: [Entry]
        }

        var reports: [String: DiskList.Entry] = [:]
        let disks = Set(devices.map(\.parentDisk)).sorted {
            $0.localizedStandardCompare($1) == .orderedAscending
        }
        for disk in disks {
            let data = Data((await list(disk)).utf8)
            let report = try? PropertyListDecoder().decode(DiskList.self, from: data)
            reports[disk] = report?.AllDisksAndPartitions.first { $0.DeviceIdentifier == disk }
        }
        var volumes = devices.map { device in
            var volume = device
            let report = reports[device.parentDisk]
            let partition = report?.Partitions?.first { $0.DeviceIdentifier == device.disk }
            let entry = device.disk == device.parentDisk ? report : partition
            volume.wholeDiskBytes = report?.bytes
            volume.partitionBytes = partition?.bytes

            // 挂载表优先；没有挂载时优先读结构化卷标，缺字段才沿用 info 的结果。
            if device.isMounted, !device.volume.isEmpty {
                if volume.volumeName.isEmpty {
                    volume.volumeName = URL(fileURLWithPath: device.volume).lastPathComponent
                }
            } else if let label = entry?.VolumeName {
                volume.volumeName = DiskSafety.isPlaceholderVolumeName(label) ? "" : label
            }
            return volume
        }

        // 先为所有真实名称和挂载目录留位，再按设备自然顺序跨盘编号。
        // 仅设置显示名，不参与 UUID、格式化身份或磁盘卷标的生成。
        var occupied = Set(neighbors.map { $0.name.lowercased() })
        for volume in volumes {
            occupied.insert(volume.volumeName.lowercased())
            if !volume.volume.isEmpty {
                occupied.insert(URL(fileURLWithPath: volume.volume).lastPathComponent.lowercased())
            }
        }
        let unnamed = volumes.indices.filter {
            volumes[$0].volumeName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }.sorted { volumes[$0].disk.localizedStandardCompare(volumes[$1].disk) == .orderedAscending }
        var suffix = 0
        for index in unnamed {
            var candidate: String
            repeat {
                candidate = suffix == 0 ? "Untitled" : "Untitled \(suffix)"
                suffix += 1
            } while !occupied.insert(candidate.lowercased()).inserted
            volumes[index].volumeName = candidate
        }

        var layouts: [String: WholeDiskLayout] = [:]
        return volumes.map { device in
            var volume = device
            let disk = device.parentDisk
            if layouts[disk] == nil {
                let entries = reports[disk]?.Partitions?.map(\.listPartition) ?? []
                layouts[disk] = WholeDiskLayout.build(
                    disk: disk,
                    entries: entries,
                    ntfs: volumes.filter { $0.parentDisk == disk },
                    neighbors: neighbors
                ).refining(readHeader: readHeader)
            }
            volume.diskLayout = layouts[disk]
            return volume
        }
    }

    /// 挂载表把同一节点打两行时，列表和自动挂载都只能看见一条。
    /// 读写优先于只读，避免残留的只读行把已经挂上的卷再挂一次。
    /// 同名不同分区（disk8s1 / disk8s2 都叫「新加卷」）不是重复，必须留两张卡。
    static func collapsingDuplicates(_ devices: [NTFSDevice]) -> [NTFSDevice] {
        var ordered: [NTFSDevice] = []
        for device in devices {
            guard let index = ordered.firstIndex(where: { $0.sameMount(as: device) }) else {
                ordered.append(device)
                continue
            }
            if device.isReadWrite && !ordered[index].isReadWrite {
                ordered[index] = merging(device, fallback: ordered[index])
            } else {
                ordered[index] = merging(ordered[index], fallback: device)
            }
        }
        return ordered
    }

    /// PE / Ventoy 这类 MBR 盘会同时冒出整盘 `diskN` 和分区 `diskNsM`。
    /// 整盘没有可挂载的文件系统，只留分区卡。无分区表的 superfloppy 整盘仍保留。
    static func droppingShadowWholeDisks(_ devices: [NTFSDevice]) -> [NTFSDevice] {
        let partitionedParents = Set(
            devices.filter { DiskSafety.isPartition($0.devicePath) }.map(\.parentDisk)
        )
        return devices.filter { device in
            guard DiskSafety.isWholeDisk(device.devicePath) else { return true }
            return !partitionedParents.contains(device.disk)
        }
    }

    /// 保留主记录的读写状态，把另一行才有的 UUID / 挂载点补上。
    private static func merging(_ primary: NTFSDevice, fallback: NTFSDevice) -> NTFSDevice {
        var device = primary
        if device.volumeUuid?.isEmpty != false { device.volumeUuid = fallback.volumeUuid }
        if device.partitionUuid?.isEmpty != false { device.partitionUuid = fallback.partitionUuid }
        if device.formatIdentity == nil { device.formatIdentity = fallback.formatIdentity }
        if device.volume.isEmpty { device.volume = fallback.volume }
        if device.capacity == nil { device.capacity = fallback.capacity }
        return device
    }

    /// 将一条挂载记录转成 NTFS 设备；非 NTFS / 未确认的 fuse 返回 nil。
    private static func deviceFromMount(
        _ mounted: MountedVolume,
        mountOut: String,
        tags: [String: String]
    ) async -> NTFSDevice? {
        if DiskSafety.isFuseDriver(mounted.driver) {
            let info = await Shell.runQuiet("/usr/sbin/diskutil", ["info", mounted.devicePath], timeout: 1.5).stdout
            guard DiskSafety.isConfirmedNTFSFuseMount(
                mountOut,
                deviceInfo: info,
                devicePath: mounted.devicePath,
                mountPoint: mounted.mountPoint
            ) else { return nil }
        } else {
            // 原生挂载：仅放行 xntfs / ntfs 明确类型
            let mountLine = "\(mounted.devicePath) on \(mounted.mountPoint) (\(mounted.options.joined(separator: ", ")))"
            let nativeNTFS = DiskSafety.isNTFSFilesystem(mountLine)
                || mounted.driver.lowercased().contains("ntfs")
                || DiskSafety.isMountedXNTFSFilesystem(
                    mountOut,
                    devicePath: mounted.devicePath,
                    mountPoint: mounted.mountPoint
                )
            guard nativeNTFS else { return nil }
        }

        return NTFSDevice(
            disk: mounted.disk,
            devicePath: mounted.devicePath,
            volume: mounted.mountPoint,
            volumeName: mounted.volumeName,
            volumeUuid: nil,
            partitionUuid: nil,
            // 只读状态只认内核挂载选项，禁止用探测结果覆盖
            isReadOnly: mounted.isReadOnly,
            options: mounted.options.joined(separator: ", "),
            isMounted: true,
            isUnmounted: false,
            canFormat: DiskSafety.canFormat(fromListTags: tags[DiskSafety.parentDiskId(mounted.disk)]),
            capacity: nil
        )
    }

    private static func infoDevice(
        path: String,
        disk: String,
        tags: [String: String],
        knownDevice: NTFSDevice?
    ) async -> (device: NTFSDevice?, neighbor: DiskDataPartition?) {
        let info = await Shell.runQuiet("/usr/sbin/diskutil", ["info", path], timeout: 1.5).stdout
        let nameField = DiskSafety.field(info, "Volume Name")
        let mount = DiskSafety.field(info, "Mount Point") ?? ""
        let mounted = DiskSafety.isSafeMountPoint(mount)
        // 空卷标的整盘也可能是没有分区表的 NTFS；仍须有明确的文件系统证据。
        let identifiedNTFS = DiskSafety.isNTFSFilesystem(info) || DiskSafety.isNTFSVolumeInfo(info)
        if DiskSafety.isWholeDisk(path), !mounted, !identifiedNTFS,
           DiskSafety.isPlaceholderVolumeName(nameField ?? "") {
            return (nil, nil)
        }
        let confirmedNTFS = identifiedNTFS
            || knownDevice.map { DiskSafety.isSameKnownVolume($0, devicePath: path, info: info) } == true
            || knownDevice.map { DiskSafety.canRetainUnmountedNTFSCandidate($0, devicePath: path, info: info) } == true
        guard confirmedNTFS else {
            return (nil, DiskDataPartition.fromInfo(info, disk: disk))
        }
        // 先保留空值，等所有磁盘的真实名称和挂载路径都已知后再编号。
        let name = nameField.flatMap { DiskSafety.isPlaceholderVolumeName($0) ? nil : $0 } ?? ""
        let volumeUUID = DiskSafety.field(info, "Volume UUID")
        let partitionUUID = DiskSafety.partitionUUID(in: info)
        // 未走挂载表的路径：系统原生挂载按只读处理；未挂载也标只读待用户选择
        let device = NTFSDevice(
            disk: disk,
            devicePath: path,
            volume: mounted ? mount : "",
            volumeName: name,
            volumeUuid: volumeUUID,
            partitionUuid: partitionUUID,
            formatIdentity: DiskSafety.formatIdentity(from: info),
            isReadOnly: true,
            options: "",
            isMounted: mounted,
            isUnmounted: !mounted,
            canFormat: DiskSafety.canFormat(fromListTags: tags[DiskSafety.parentDiskId(disk)]),
            capacity: nil
        )
        return (device, nil)
    }

    static func resolvedVolumeUUID(scanned: String?, known: String?) -> String? {
        guard let scanned, !scanned.isEmpty else { return known }
        return scanned
    }

    private static func volumeIdentity(_ path: String) async -> (volume: String?, partition: String?, format: FormatIdentity?) {
        let info = await Shell.runQuiet("/usr/sbin/diskutil", ["info", path], timeout: 1.2).stdout
        return (
            volume: DiskSafety.field(info, "Volume UUID"),
            partition: DiskSafety.partitionUUID(in: info),
            format: DiskSafety.formatIdentity(from: info)
        )
    }

    private static func capacity(volume: String, devicePath: String, previous: Capacity?) async -> Capacity? {
        async let partitionTask = diskutilCapacity(devicePath)
        async let dfRowTask = dfRow(volume: volume)
        let partition = await partitionTask
        let df = VolumeCapacity.trustedDf(
            await dfRowTask,
            devicePath: devicePath,
            volume: volume,
            partitionTotal: partition?.total
        )
        return VolumeCapacity.resolve(df: df, partition: partition, previous: previous)
    }

    private static func dfRow(volume: String) async -> VolumeCapacity.DfRow? {
        guard !volume.isEmpty else { return nil }
        let result = await Shell.runQuiet("/bin/df", ["-Pk", volume], timeout: 1.5)
        return VolumeCapacity.parseDf(result.stdout)
    }

    private static func diskutilCapacity(_ path: String) async -> Capacity? {
        let info = await Shell.runQuiet("/usr/sbin/diskutil", ["info", path], timeout: 1.5).stdout
        return VolumeCapacity.parseDiskutil(info)
    }
}
