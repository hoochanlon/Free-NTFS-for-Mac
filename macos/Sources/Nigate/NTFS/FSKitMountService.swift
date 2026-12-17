import Foundation
import NigateFSKitCore
import ObjectiveC
import os.log

#if canImport(FSKit)
import FSKit
#endif

/// 主应用侧 FSKit 挂载入口。
///
/// 优先：`FSClient.mountSingleVolume` + block-device proxy（需要 fskit.mount entitlement）。
/// 回退：`mount -t NigateNTFS`（扩展已注册时由 fskitd 接管）。
@MainActor
enum FSKitMountService {
    private static let log = Logger(subsystem: NigateFSKit.moduleIdentifier, category: "mount")

    static func mount(
        device: NTFSDevice,
        readOnly: Bool,
        run: (_ args: [String], _ password: inout String, _ refreshKey: String, _ name: String, _ timeout: TimeInterval) async throws -> ShellResult,
        password: inout String
    ) async throws -> String {
        try await assertControlPlaneReady()

        log.notice("mount device=\(device.disk, privacy: .public) requestedRO=\(readOnly, privacy: .public)")
        let clientError = await mountViaFSClient(device: device, readOnly: readOnly)
        let route: String
        if let clientError {
            let error = clientError as NSError
            log.notice("FSClient failed device=\(device.disk, privacy: .public) domain=\(error.domain, privacy: .public) code=\(error.code, privacy: .public) detail=\(error.localizedDescription, privacy: .private); trying mount -t")
            route = try await mountViaMountCommand(
                device: device,
                readOnly: readOnly,
                run: run,
                password: &password
            )
        } else {
            route = "FSClient"
        }
        log.notice("mount returned device=\(device.disk, privacy: .public) route=\(route, privacy: .public)")

        // 在所有挂载路径之外校验。只读降级不应触发下一条挂载命令。
        // 还原只读的后置条件由 MountService.assertMountedReadOnly 单独检查。
        if !readOnly {
            try await assertMountedReadWrite(devicePath: device.devicePath, name: device.volumeName) {
                let result = await Shell.runQuiet("/sbin/mount", timeout: 2)
                return result.ok ? MountTable.parse(result.stdout) : nil
            }
        }
        let backend = clientError == nil ? "FSKit" : "FSKit (\(NigateFSKit.shortName))"
        return L10n.t(
            readOnly ? "messages.fsKitMountReadOnlySuccess" : "messages.fsKitMountReadWriteSuccess",
            ["name": device.volumeName, "backend": backend]
        )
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

    // MARK: - Private

    private static func assertControlPlaneReady() async throws {
        // 挂载前再探测一次，避免启动后用户刚启用扩展却仍读到旧快照。
        let state = await FSKitControlPlaneService.probe()
        MountBackendPolicy.updateControlPlaneState(state)
        guard state.isControlPlaneAvailable else {
            throw AppError.fsKitUnavailable
        }
    }

    private static func mountViaFSClient(device: NTFSDevice, readOnly: Bool) async -> Error? {
        // mountSingleVolume 是 macOS 27 才导出的 V3 API；旧系统直接走 mount(8)。
        guard #available(macOS 27.0, *) else {
            return AppError.failed("mountSingleVolume unavailable")
        }
        #if canImport(FSKit)
        guard let resource = FSBlockDeviceResourceProxy.make(bsdName: device.disk, writable: !readOnly) else {
            return AppError.failed("无法创建 FSBlockDeviceResource proxy")
        }
        var options: [String] = []
        if readOnly {
            options.append("rdonly")
        }
        do {
            _ = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<URL, Error>) in
                FSClient.shared.mountSingleVolume(
                    resource: resource,
                    bundleID: NigateFSKit.moduleIdentifier,
                    options: options
                ) { url, error in
                    if let error {
                        cont.resume(throwing: error)
                    } else if let url {
                        cont.resume(returning: url)
                    } else {
                        cont.resume(throwing: AppError.failed("FSKit mount returned empty path"))
                    }
                }
            }
            return nil
        } catch {
            return error
        }
        #else
        return AppError.fsKitUnavailable
        #endif
    }

    private static func mountViaMountCommand(
        device: NTFSDevice,
        readOnly: Bool,
        run: (_ args: [String], _ password: inout String, _ refreshKey: String, _ name: String, _ timeout: TimeInterval) async throws -> ShellResult,
        password: inout String
    ) async throws -> String {
        let mounts = MountTable.parse(await Shell.runQuiet("/sbin/mount", timeout: 3).stdout)
        let mountPoint = VolumeMountPoint.allocate(for: device, mounts: mounts)
        guard DiskSafety.isSafeMountPoint(mountPoint) else {
            throw AppError.invalidPath
        }

        _ = try await run(
            ["mkdir", "-p", mountPoint],
            &password,
            "messages.passwordDialog.mountDevice",
            device.volumeName,
            30
        )

        var args = ["mount", "-t", NigateFSKit.shortName]
        if readOnly {
            args += ["-o", "rdonly"]
        }
        args += [device.devicePath, mountPoint]

        do {
            _ = try await run(
                args,
                &password,
                "messages.passwordDialog.mountDeviceRetry",
                device.volumeName,
                15
            )
            return "mount -t"
        } catch AppError.cancelled {
            throw AppError.cancelled
        } catch {
            let failure = error as NSError
            log.notice("mount -t failed device=\(device.disk, privacy: .public) domain=\(failure.domain, privacy: .public) code=\(failure.code, privacy: .public); trying diskutil")
            // 部分系统更认 diskutil + filesystem 选项
            var diskutilArgs = ["diskutil", "mount"]
            if readOnly {
                diskutilArgs.append("readOnly")
            }
            diskutilArgs += ["-mountOptions", "filesystem=\(NigateFSKit.shortName)", device.devicePath]
            do {
                _ = try await run(
                    diskutilArgs,
                    &password,
                    "messages.passwordDialog.mountDeviceRetry",
                    device.volumeName,
                    15
                )
                return "diskutil"
            } catch AppError.cancelled {
                throw AppError.cancelled
            } catch {
                throw AppError.failed(
                    "FSKit 挂载失败（FSClient 与 mount -t \(NigateFSKit.shortName) 均未成功）。请确认扩展已在“系统设置 → 文件系统扩展”中启用。底层错误: \(error.localizedDescription)"
                )
            }
        }
    }
}

#if canImport(FSKit)
/// 公开头文件未导出 proxy factory；运行时 selector 已验证存在。
@available(macOS 15.4, *)
enum FSBlockDeviceResourceProxy {
    static func make(bsdName: String, writable: Bool) -> FSBlockDeviceResource? {
        let cls: AnyClass = FSBlockDeviceResource.self
        let sel = NSSelectorFromString("proxyResourceForBSDName:isWritable:")
        guard let method = class_getClassMethod(cls, sel) else {
            return nil
        }
        typealias Factory = @convention(c) (AnyClass, Selector, NSString, Bool) -> FSBlockDeviceResource?
        let impl = unsafeBitCast(method_getImplementation(method), to: Factory.self)
        return impl(cls, sel, bsdName as NSString, writable)
    }
}
#endif
