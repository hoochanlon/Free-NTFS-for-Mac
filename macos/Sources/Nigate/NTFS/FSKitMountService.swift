import Foundation
import NigateFSKitCore
import os.log

/// MountService 在卸载前检查扩展授权。这里只请求指定的 FSKit 模块，
/// 不使用会按分区类型重新选择系统 NTFS 驱动的 diskutil mount。
@MainActor
enum FSKitMountService {
    private static let log = Logger(subsystem: NigateFSKit.moduleIdentifier, category: "mount")

    static func mount(
        device: NTFSDevice,
        readOnly: Bool,
        run: (_ args: [String], _ password: inout String, _ refreshKey: String, _ name: String, _ timeout: TimeInterval) async throws -> ShellResult,
        password: inout String
    ) async throws -> DeviceActionSuccess {
        let mounts = MountTable.parse(await Shell.runQuiet("/sbin/mount", timeout: 3).stdout)
        let mountPoint = VolumeMountPoint.allocate(for: device, mounts: mounts)
        guard DiskSafety.isSafeMountPoint(mountPoint) else { throw AppError.invalidPath }

        _ = try await run(
            ["mkdir", "-p", mountPoint], &password,
            "messages.passwordDialog.mountDevice", device.volumeName, 30
        )
        try await mountModule(devicePath: device.devicePath, mountPoint: mountPoint, readOnly: readOnly) { args in
            _ = try await run(args, &password, "messages.passwordDialog.mountDeviceRetry", device.volumeName, 15)
        }

        // 还原只读由 MountService.assertMountedReadOnly 校验。读写必须确认扩展和写权限。
        if !readOnly {
            try await assertMountedReadWrite(devicePath: device.devicePath, name: device.volumeName) {
                let result = await Shell.runQuiet("/sbin/mount", timeout: 2)
                return result.ok ? MountTable.parse(result.stdout) : nil
            }
        }
        return DeviceActionSuccess(
            key: readOnly ? "messages.fsKitMountReadOnlySuccess" : "messages.fsKitMountReadWriteSuccess",
            params: ["backend": "FSKit (\(NigateFSKit.shortName))"]
        )
    }

    /// -F 只使用 FSKit，-t 指定扩展声明的 FSShortName。由系统 mount 处理块设备。
    static func mountModule(
        devicePath: String, mountPoint: String, readOnly: Bool,
        execute: ([String]) async throws -> Void
    ) async throws {
        guard !Task.isCancelled else { throw AppError.cancelled }
        let args = ["/sbin/mount", "-F", "-t", NigateFSKit.shortName, "-o",
                    readOnly ? "rdonly" : "rw", devicePath, mountPoint]
        log.notice("mount device=\(devicePath, privacy: .public) requestedRO=\(readOnly, privacy: .public) route=mount -F")
        do {
            try await execute(args)
        } catch {
            // 保留原始错误和取消语义；不能把命令失败变成一次系统只读挂载。
            log.error("mount -F failed device=\(devicePath, privacy: .public) detail=\(error.localizedDescription, privacy: .private)")
            throw error
        }
    }

    /// 挂载表可能滞后或被系统重新挂载。只接受同一分区、同一挂载点连续三次读写。
    /// 单独的 fskit 选项不能证明是本扩展，文件系统名与扩展 FSStatFSResult 一致。
    static func assertMountedReadWrite(
        devicePath: String,
        name: String,
        interval: Duration = .milliseconds(250),
        readMounts: () async -> [MountedVolume]?
    ) async throws {
        var previousPoint: String?
        var consecutive = 0
        var rows: [MountedVolume] = []
        for attempt in 0..<7 {
            if attempt > 0 {
                do { try await Task.sleep(for: interval) }
                catch { throw AppError.cancelled }
            }
            guard !Task.isCancelled else { throw AppError.cancelled }
            guard let mounts = await readMounts() else {
                // 读取失败时不能沿用上次结果，也不连续等待多个命令超时。
                rows = []
                break
            }
            guard !Task.isCancelled else { throw AppError.cancelled }
            rows = MountTable.rows(for: devicePath, in: mounts)
            guard rows.count == 1, let row = rows.first,
                  row.driver == NigateFSKit.shortName.lowercased(), !row.isReadOnly else {
                consecutive = 0
                continue
            }
            consecutive = row.mountPoint == previousPoint ? consecutive + 1 : 1
            previousPoint = row.mountPoint
            if consecutive == 3 {
                log.notice("verified device=\(devicePath, privacy: .public) driver=\(row.driver, privacy: .public) readOnly=false")
                return
            }
        }
        guard !Task.isCancelled else { throw AppError.cancelled }
        let drivers = rows.map { "\($0.driver):\($0.isReadOnly ? "ro" : "rw")" }.joined(separator: ",")
        log.error("RW not confirmed device=\(devicePath, privacy: .public) rows=\(rows.count, privacy: .public) drivers=\(drivers, privacy: .public)")
        let readOnly = !rows.isEmpty && rows.allSatisfy(\.isReadOnly)
        let key = readOnly ? "messages.fsKitMountReadOnlyFallback" : "messages.fsKitMountUnverified"
        throw AppError.failed(L10n.t(key, ["name": name]))
    }
}
