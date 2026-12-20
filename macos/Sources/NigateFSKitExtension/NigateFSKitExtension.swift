import Foundation
import FSKit
import NigateFSKitCore
import os.log

// SwiftPM 下 C 引擎是独立 target；Xcode 工程里通过 bridging header 注入。
#if canImport(NigateNTFSEngine)
import NigateNTFSEngine
#endif

private let log = Logger(subsystem: NigateFSKit.moduleIdentifier, category: "fs")

@available(macOS 15.4, *)
extension FSTaskOptions {
    // 只记录访问模式，避免把卷名、路径或其他原始参数写进公开日志。
    func nigateRequiresReadOnly(for resource: FSBlockDeviceResource, phase: String) -> Bool {
        var modes: [String] = []
        var optionRO = false
        for argument in taskOptions {
            for token in argument.split(separator: ",") {
                let mode = token.trimmingCharacters(in: .whitespaces).lowercased()
                switch mode {
                case "rdonly", "ro", "readonly": optionRO = true
                case "rw": break
                default: continue
                }
                modes.append(mode)
            }
        }
        let access = modes.isEmpty ? "default" : modes.joined(separator: ",")
        let writable = resource.isWritable
        log.notice("\(phase, privacy: .public) device=\(resource.bsdName, privacy: .public) access=\(access, privacy: .public) writable=\(writable, privacy: .public)")
        return optionRO || !writable
    }
}

@available(macOS 15.4, *)
final class NigateFSFileSystem: FSUnaryFileSystem, FSUnaryFileSystemOperations, FSManageableResourceMaintenanceOperations {
    private var loadedVolume: NigateNTFSVolume?

    func probeResource(
        resource: FSResource,
        replyHandler: @escaping (FSProbeResult?, (any Error)?) -> Void
    ) {
        guard let block = resource as? FSBlockDeviceResource else {
            replyHandler(.notRecognized, nil)
            return
        }

        let ioBox = BlockIOBox(resource: block, readOnly: true)
        var io = ioBox.makeIO()
        var nameBuf = [CChar](repeating: 0, count: 256)
        let rc = withExtendedLifetime(ioBox) {
            nigate_ntfs_probe_boot(&io, &nameBuf, nameBuf.count)
        }
        switch rc {
        case 1:
            let name = stringFromBytes(nameBuf)
            let container = FSContainerIdentifier()
            let display = name.isEmpty ? NigateFSKit.fileSystemName : name
            // 可写资源声明 usable；只读/受限声明 limited，避免强行 RW。
            let writable = block.isWritable
            log.info("probe NTFS device=\(block.bsdName, privacy: .public) writable=\(writable, privacy: .public)")
            if writable {
                replyHandler(.usable(name: display, containerID: container), nil)
            } else {
                replyHandler(.usableButLimited(name: display, containerID: container), nil)
            }
        case 0:
            replyHandler(.notRecognized, nil)
        default:
            log.error("probe failed device=\(block.bsdName, privacy: .public) rc=\(rc, privacy: .public)")
            replyHandler(nil, posixError(EIO))
        }
    }

    func loadResource(
        resource: FSResource,
        options: FSTaskOptions,
        replyHandler: @escaping (FSVolume?, (any Error)?) -> Void
    ) {
        guard let block = resource as? FSBlockDeviceResource else {
            replyHandler(
                nil,
                NSError(
                    domain: NigateFSKit.moduleIdentifier,
                    code: 3,
                    userInfo: [NSLocalizedDescriptionKey: "NigateNTFS only supports block device resources"]
                )
            )
            return
        }

        let requestedRO = options.nigateRequiresReadOnly(for: block, phase: "load")
        do {
            let volume = try NigateNTFSVolume(resource: block, readOnly: requestedRO)
            loadedVolume = volume
            replyHandler(volume, nil)
        } catch {
            replyHandler(nil, error)
        }
    }

    func unloadResource(
        resource: FSResource,
        options: FSTaskOptions,
        replyHandler: @escaping ((any Error)?) -> Void
    ) {
        loadedVolume = nil
        replyHandler(nil)
    }

    func didFinishLoading() {
        log.info("Nigate FSKit extension ready")
    }

    // MARK: - Maintenance (required for block resources; format/check 走主应用)

    // 注意：ObjC 的 (nullable 返回 + NSError**) 在 Swift 侧收敛为 `throws -> Progress`，
    // 返回值不能是可选类型，否则不满足 @objc requirement。
    func startCheck(
        task: FSTask,
        options: FSTaskOptions
    ) throws -> Progress {
        throw posixError(ENOTSUP)
    }

    func startFormat(
        task: FSTask,
        options: FSTaskOptions
    ) throws -> Progress {
        throw posixError(ENOTSUP)
    }
}

@available(macOS 15.4, *)
@main
struct NigateFSKitExtension: UnaryFileSystemExtension {
    var fileSystem: NigateFSFileSystem {
        NigateFSFileSystem()
    }
}
