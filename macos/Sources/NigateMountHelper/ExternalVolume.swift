import Foundation
import NigateMountIPC

/// Experimental path: only a verified physical external partition. Never force-unmount,
/// format, repair, relabel, accept command arguments, or use the user's Homebrew libraries.
struct ExternalVolume {
    let request: MountRequest
    let installation: MountInstallation
    let uid: uid_t
    let gid: gid_t
    private var node: String { "/dev/" + request.disk }
    private let diskutil = URL(fileURLWithPath: "/usr/sbin/diskutil")

    func perform() -> MountReply {
        guard let before = inspect() else { return .unsupported }
        if request.operation == .mount {
            guard before["WritableMedia"] as? Bool == true,
                  FileManager.default.isExecutableFile(atPath: installation.driver.path) else { return .unsupported }
        }
        if before["MountPoint"] as? String != nil {
            guard run(diskutil, ["unmount", node]) != nil else { return .failed }
        }
        guard let after = inspect(), after["MountPoint"] == nil else { return .failed }
        switch request.operation {
        case .unmount: return .success
        case .restore:
            return run(diskutil, ["mount", "readOnly", node]) == nil ? .failed : .success
        case .mount:
            // Allocate an empty, unique, root-owned directory. Do not follow existing paths.
            var path = Array("/Volumes/Nigate-\(request.disk)-XXXXXX".utf8CString)
            guard mkdtemp(&path) != nil else { return .failed }
            let point = String(cString: path)
            let args = ["-olocal", "-oallow_other", "-oauto_xattr", "-ouid=\(uid)", "-ogid=\(gid)",
                        "-oumask=077", "-onosuid", "-onodev", "-onoatime", node, point]
            guard run(installation.driver, args) != nil else {
                rmdir(point)
                return .failed
            }
            return .success
        }
    }

    private func inspect() -> [String: Any]? {
        guard let data = run(diskutil, ["info", "-plist", node], capture: true),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              request.matches(info), let size = info["DeviceBlockSize"] as? Int,
              [512, 1024, 2048, 4096].contains(size) else { return nil }
        // A GPT Microsoft Basic Data partition is not necessarily NTFS.
        let descriptor = open(node, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
        guard descriptor >= 0 else { return nil }
        defer { close(descriptor) }
        var device = stat()
        var sector = [UInt8](repeating: 0, count: size)
        guard fstat(descriptor, &device) == 0, device.st_mode & S_IFMT == S_IFBLK,
              pread(descriptor, &sector, size, 0) == size,
              sector[3..<11].elementsEqual("NTFS    ".utf8),
              sector[510] == 0x55, sector[511] == 0xaa else { return nil }
        return info
    }

    private func run(_ tool: URL, _ arguments: [String], capture: Bool = false) -> Data? {
        let process = Process()
        process.executableURL = tool
        process.arguments = arguments
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": "/var/root", "LC_ALL": "C"]
        process.currentDirectoryURL = URL(fileURLWithPath: "/")
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let output = capture ? Pipe() : nil
        process.standardOutput = output ?? FileHandle.nullDevice as Any
        do { try process.run() } catch { return nil }
        let timeout = DispatchWorkItem {
            if process.isRunning { process.terminate() }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + 25, execute: timeout)
        defer { timeout.cancel() }
        let data = output?.fileHandleForReading.readDataToEndOfFile() ?? Data()
        process.waitUntilExit()
        return process.terminationStatus == 0 && process.terminationReason == .exit ? data : nil
    }
}
