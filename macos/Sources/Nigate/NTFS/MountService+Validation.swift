import Foundation
import NigateFSKitCore

extension MountService {
    /// 仅校验设备节点仍指向同一 identifier（可选 UUID），用于写盘后的 remount。
    func assertDeviceNodePresent(_ device: NTFSDevice) async throws {
        guard DiskSafety.isMountableNode(device.devicePath),
              device.devicePath == "/dev/\(device.disk)" else {
            throw AppError.invalidPath
        }
        let result = await Shell.runQuiet("/usr/sbin/diskutil", ["info", device.devicePath], timeout: 5)
        guard result.ok,
              let identifier = DiskSafety.field(result.stdout, "Device Identifier"),
              identifier == device.disk else {
            throw AppError.invalidPath
        }
        guard DiskSafety.knownUUIDsMatch(device, info: result.stdout) else {
            throw AppError.invalidPath
        }
    }

    func assertNTFSPartitionForMount(_ device: NTFSDevice, passwordOverride: String?) async throws -> String? {
        guard DiskSafety.isMountableNode(device.devicePath),
              device.devicePath == "/dev/\(device.disk)" else {
            throw AppError.invalidPath
        }
        let info = await Shell.runQuiet("/usr/sbin/diskutil", ["info", device.devicePath], timeout: 5)
        guard info.ok,
              DiskSafety.field(info.stdout, "Device Identifier") == device.disk,
              DiskSafety.knownUUIDsMatch(device, info: info.stdout) else {
            throw AppError.userMessage(L10n.t("errors.volumeChanged"))
        }
        if DiskSafety.isNTFSFilesystem(info.stdout) || DiskSafety.isNTFSVolumeInfo(info.stdout) {
            return passwordOverride
        }
        guard DiskSafety.requiresUnmountedNTFSProbe(device, devicePath: device.devicePath, info: info.stdout) else {
            try await assertNTFSPartition(device)
            return passwordOverride
        }
        guard let probe = PathLookup.sibling(of: await PathLookup.ntfs3g(), named: "ntfs-3g.probe") else {
            throw AppError.missingTool("ntfs-3g.probe")
        }
        var password: String
        if let passwordOverride {
            password = passwordOverride
        } else {
            password = try await askPassword(
                "messages.passwordDialog.mountDevice",
                ["name": device.volumeName]
            )
        }
        let result: ShellResult
        do {
            result = try await Privilege.sudo([probe, "--readonly", device.devicePath], password: password, timeout: 8)
        } catch AppError.incorrectPassword {
            try await rejectPassword()
            password = try await askPassword("messages.passwordDialog.mountDevice", ["name": device.volumeName])
            result = try await Privilege.sudo([probe, "--readonly", device.devicePath], password: password, timeout: 8)
        }
        guard result.ok else {
            throw AppError.userMessage(L10n.t("errors.volumeChanged"))
        }
        return password
    }

    func assertNTFSPartition(_ device: NTFSDevice, forEject: Bool = false) async throws {
        guard DiskSafety.isMountableNode(device.devicePath),
              device.devicePath == "/dev/\(device.disk)" else {
            throw AppError.invalidPath
        }
        let result = await Shell.runQuiet("/usr/sbin/diskutil", ["info", device.devicePath], timeout: 5)
        guard result.ok,
              let identifier = DiskSafety.field(result.stdout, "Device Identifier"),
              identifier == device.disk else {
            throw AppError.userMessage(L10n.t("errors.volumeChanged"))
        }
        guard DiskSafety.knownUUIDsMatch(device, info: result.stdout) else {
            throw AppError.userMessage(L10n.t("errors.volumeChanged"))
        }
        // 仅接受 diskutil 的实际文件系统字段；分区表类型不等于文件系统类型。
        if DiskSafety.isNTFSFilesystem(result.stdout) || DiskSafety.isNTFSVolumeInfo(result.stdout) {
            return
        }
        if DiskSafety.isSameKnownVolume(device, devicePath: device.devicePath, info: result.stdout) {
            return
        }
        if forEject && DiskSafety.canEjectUnmountedCandidate(device, info: result.stdout) {
            return
        }

        guard DiskSafety.field(result.stdout, "Mounted")?.caseInsensitiveCompare("Yes") == .orderedSame,
              let mountPoint = DiskSafety.field(result.stdout, "Mount Point"),
              !mountPoint.isEmpty,
              mountPoint != "Not applicable",
              mountPoint != "none" else {
            throw AppError.userMessage(L10n.t("errors.volumeChanged"))
        }
        let mounts = await Shell.runQuiet("/sbin/mount", timeout: 3)
        guard (try? MountTable.snapshot(mounts)) != nil else {
            throw AppError.userMessage(L10n.t("errors.volumeChanged"))
        }
        // 原生 xntfs，或已确认的 macfuse/ntfs-3g 挂载事实
        if DiskSafety.isMountedXNTFSFilesystem(
            mounts.stdout,
            devicePath: device.devicePath,
            mountPoint: mountPoint
        ) || DiskSafety.isConfirmedNTFSFuseMount(
            mounts.stdout,
            deviceInfo: result.stdout,
            devicePath: device.devicePath,
            mountPoint: mountPoint
        ) {
            return
        }
        throw AppError.userMessage(L10n.t("errors.volumeChanged"))
    }

    func assertFormattable(_ parent: String, partition: NTFSDevice) async throws {
        let parentResult = await Shell.runQuiet("/usr/sbin/diskutil", ["info", parent], timeout: 5)
        let partitionResult = await Shell.runQuiet("/usr/sbin/diskutil", ["info", partition.devicePath], timeout: 5)
        let bootResult = await Shell.runQuiet("/usr/sbin/diskutil", ["info", "/"], timeout: 5)
        let listResult = await Shell.runQuiet("/usr/sbin/diskutil", ["list", parent], timeout: 5)
        guard parentResult.ok, partitionResult.ok, bootResult.ok, listResult.ok,
              !parentResult.stdout.isEmpty, !partitionResult.stdout.isEmpty, !bootResult.stdout.isEmpty,
              DiskSafety.field(partitionResult.stdout, "Device Identifier") == partition.disk,
              DiskSafety.hasMatchingFormatIdentity(partition, info: partitionResult.stdout),
              DiskSafety.canFormat(fromListTags: DiskSafety.parentDiskTags(from: listResult.stdout)[DiskSafety.parentDiskId(parent)]) else {
            throw AppError.formatNotAllowed
        }
        let bootId = DiskSafety.bootWholeDiskId(fromBootInfo: bootResult.stdout)
        guard DiskSafety.isExternalFormattable(
            parentInfo: parentResult.stdout,
            bootWholeDiskId: bootId,
            parentDiskId: DiskSafety.parentDiskId(parent)
        ) else {
            throw AppError.formatNotAllowed
        }
    }

    func assertPostEraseTarget(parent: String, dataPath: String) async throws {
        guard DiskSafety.isWholeDisk(parent),
              DiskSafety.isPartition(dataPath),
              DiskSafety.parentDiskPath(dataPath) == parent else {
            throw AppError.formatNotAllowed
        }
        let parentInfo = await Shell.runQuiet("/usr/sbin/diskutil", ["info", parent], timeout: 5)
        let dataInfo = await Shell.runQuiet("/usr/sbin/diskutil", ["info", dataPath], timeout: 5)
        let bootInfo = await Shell.runQuiet("/usr/sbin/diskutil", ["info", "/"], timeout: 5)
        let list = await Shell.runQuiet("/usr/sbin/diskutil", ["list", parent], timeout: 5)
        let parentID = DiskSafety.parentDiskId(parent)
        let dataID = dataPath.replacingOccurrences(of: "/dev/", with: "")
        let bootID = DiskSafety.bootWholeDiskId(fromBootInfo: bootInfo.stdout)
        guard parentInfo.ok, dataInfo.ok, bootInfo.ok, list.ok,
              DiskSafety.canFormat(fromListTags: DiskSafety.parentDiskTags(from: list.stdout)[parentID]),
              DiskSafety.isExternalFormattable(parentInfo: parentInfo.stdout, bootWholeDiskId: bootID, parentDiskId: parentID),
              DiskSafety.field(dataInfo.stdout, "Device Identifier") == dataID,
              DiskSafety.field(dataInfo.stdout, "Whole")?.caseInsensitiveCompare("No") == .orderedSame,
              dataInfo.stdout.localizedCaseInsensitiveContains("exfat") else {
            throw AppError.formatNotAllowed
        }
    }
}
