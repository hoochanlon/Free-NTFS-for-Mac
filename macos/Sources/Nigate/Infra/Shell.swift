import Foundation
import Darwin

struct ShellResult: Sendable {
    var stdout: String
    var stderr: String
    var status: Int32

    var ok: Bool { status == 0 }
    var text: String {
        let out = stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let err = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        return out.isEmpty ? err : out
    }
}

enum Shell {
    // Privileged and dependency commands must not inherit PATH or loader settings from the user shell.
    /// diskutil / mount 子进程只应看到系统路径，避免命中 Homebrew 的 mount_ntfs（会再调 ntfs-3g）。
    static let systemPath = [
        "/usr/bin", "/bin", "/usr/sbin", "/sbin"
    ]

    static let trustedPath = systemPath + [
        "/opt/homebrew/bin", "/opt/homebrew/sbin",
        "/usr/local/bin", "/usr/local/sbin"
    ]

    private static let trustedRoots = [
        "/opt/homebrew", "/usr/local", "/usr/bin", "/bin", "/usr/sbin", "/sbin"
    ]

    static var extraPath: [String] { trustedPath }

    static var environment: [String: String] {
        [
            "PATH": trustedPath.joined(separator: ":"),
            "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
            "LANG": "C",
            "LC_ALL": "C"
        ]
    }

    static func which(_ name: String) -> String? {
        trustedExecutable(name)
    }

    static func trustedExecutable(_ nameOrPath: String) -> String? {
        let candidate: String?
        if nameOrPath.hasPrefix("/") {
            candidate = nameOrPath
        } else {
            candidate = trustedPath
                .map { "\($0)/\(nameOrPath)" }
                .first { FileManager.default.isExecutableFile(atPath: $0) }
        }
        guard let candidate,
              FileManager.default.isExecutableFile(atPath: candidate) else { return nil }
        let resolved = URL(fileURLWithPath: candidate).resolvingSymlinksInPath().path
        guard FileManager.default.isExecutableFile(atPath: resolved), isTrustedPath(resolved) else {
            return nil
        }
        return resolved
    }

    static func exists(_ path: String) -> Bool {
        if FileManager.default.fileExists(atPath: path) { return true }
        if !path.hasPrefix("/System/Volumes/Data") {
            return FileManager.default.fileExists(atPath: "/System/Volumes/Data" + path)
        }
        return false
    }

    static func run(
        _ launchPath: String,
        _ args: [String] = [],
        timeout: TimeInterval = 15,
        env: [String: String]? = nil,
        standardInput: Data? = nil,
        interruptOnCancel: Bool = true
    ) async throws -> ShellResult {
        guard let executable = trustedExecutable(launchPath) else {
            throw AppError.missingTool("不受信任或不存在的可执行文件: \(launchPath)")
        }
        let command = ShellCommand()
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await command.run(
                executable, args, environment: env ?? environment, input: standardInput, timeout: timeout
            )
        } onCancel: {
            // 已开始的提权写盘命令不能因为外层任务取消而被中途杀掉。
            if interruptOnCancel { command.cancel() }
        }
    }

    static func runQuiet(_ launchPath: String, _ args: [String] = [], timeout: TimeInterval = 8) async -> ShellResult {
        (try? await run(launchPath, args, timeout: timeout)) ?? ShellResult(stdout: "", stderr: "", status: -1)
    }

    private static func isTrustedPath(_ path: String) -> Bool {
        trustedRoots.contains { path == $0 || path.hasPrefix($0 + "/") }
    }
}

/// 每条命令独立排队。所有可变状态（包括管道、超时与退出回调）只在 queue 上访问。
private final class ShellCommand: @unchecked Sendable {
    private let queue = DispatchQueue(label: "io.hoochanlon.github.command")
    private let process = Process()
    private var continuation: CheckedContinuation<ShellResult, Error>?
    private var failure: Error?
    private var stdout = Data()
    private var stderr = Data()
    private var readers: [DispatchSourceRead] = []
    private var writer: DispatchSourceWrite?
    private var input = Data()

    func run(
        _ executable: String, _ args: [String], environment: [String: String], input: Data?, timeout: TimeInterval
    ) async throws -> ShellResult {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [self] in
                if let failure { continuation.resume(throwing: failure); return }
                self.continuation = continuation
                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = args
                process.environment = environment
                let out = Pipe(), err = Pipe()
                process.standardOutput = out
                process.standardError = err
                do {
                    try capture(out.fileHandleForReading, into: \.stdout)
                    try capture(err.fileHandleForReading, into: \.stderr)
                    if let input {
                        let pipe = Pipe()
                        process.standardInput = pipe
                        try send(input, to: pipe.fileHandleForWriting)
                    } else {
                        process.standardInput = FileHandle.nullDevice
                    }
                    process.terminationHandler = { [self] _ in
                        queue.async { [self] in finish() }
                    }
                    try process.run()
                } catch {
                    failure = error
                    finish()
                    return
                }
                if timeout > 0 {
                    queue.asyncAfter(deadline: .now() + timeout) { [weak self] in
                        self?.stop(AppError.timeout(L10n.t("messages.operationTimeout")))
                    }
                }
            }
        }
    }

    func cancel() {
        queue.async { [self] in
            // onCancel 可能先于 run 入队。
            if continuation == nil { failure = CancellationError() }
            else { stop(CancellationError()) }
        }
    }

    private func stop(_ reason: Error) {
        guard continuation != nil, failure == nil, process.isRunning else { return }
        failure = reason
        process.terminate()
        // 发送信号不等于进程已经退出。只有退出回调能交还设备队列。
        queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, continuation != nil, process.isRunning else { return }
            Darwin.kill(process.processIdentifier, SIGKILL)
        }
    }

    private func nonblocking(_ fd: Int32) throws {
        let flags = fcntl(fd, F_GETFL)
        guard flags >= 0, fcntl(fd, F_SETFL, flags | O_NONBLOCK) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    private func capture(_ handle: FileHandle, into key: ReferenceWritableKeyPath<ShellCommand, Data>) throws {
        let fd = handle.fileDescriptor
        try nonblocking(fd)
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in self?.drain(fd, into: key) }
        source.setCancelHandler { try? handle.close() }
        readers.append(source)
        source.resume()
    }

    // 两路在运行中就要读。每次限量，避免连续输出饿死另一路和超时回调。
    private func drain(_ fd: Int32, into key: ReferenceWritableKeyPath<ShellCommand, Data>) {
        var buffer = [UInt8](repeating: 0, count: 16384)
        for _ in 0..<64 {
            let count = Darwin.read(fd, &buffer, buffer.count)
            if count < 0 && errno == EINTR { continue }
            if count < 0 && errno == EAGAIN { return }
            if count <= 0 {
                if count < 0 {
                    let error = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
                    if process.isRunning { stop(error) }
                    else if failure == nil { failure = error }
                }
                readers.first { $0.handle == UInt(fd) }?.cancel()
                return
            }
            self[keyPath: key].append(buffer, count: count)
        }
    }

    private func send(_ data: Data, to handle: FileHandle) throws {
        let fd = handle.fileDescriptor
        try nonblocking(fd)
        guard fcntl(fd, F_SETNOSIGPIPE, 1) == 0 else { throw POSIXError(.EIO) }
        input = data
        let source = DispatchSource.makeWriteSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in
            guard let self else { return }
            let count = input.withUnsafeBytes { Darwin.write(fd, $0.baseAddress, $0.count) }
            if count < 0 && (errno == EINTR || errno == EAGAIN) { return }
            if count < 0 {
                // sudo 有有效票据时可能根本不读取 stdin，由退出状态决定结果。
                if errno != EPIPE { stop(POSIXError(.EIO)) }
                writer?.cancel()
                return
            }
            input.removeFirst(count)
            if input.isEmpty { writer?.cancel() }
        }
        source.setCancelHandler { try? handle.close() }
        writer = source
        source.resume()
    }

    private func finish() {
        guard let continuation else { return }
        self.continuation = nil
        process.terminationHandler = nil
        writer?.cancel()
        // 直接子进程已退出。只取管道剩余数据，不等继承写端的后台挂载进程退出。
        for (i, source) in readers.enumerated() where !source.isCancelled {
            if failure == nil { drain(Int32(source.handle), into: i == 0 ? \.stdout : \.stderr) }
            source.cancel()
        }
        if let failure { continuation.resume(throwing: failure); return }
        continuation.resume(returning: ShellResult(
            stdout: String(decoding: stdout, as: UTF8.self), stderr: String(decoding: stderr, as: UTF8.self),
            status: process.terminationStatus
        ))
    }
}
