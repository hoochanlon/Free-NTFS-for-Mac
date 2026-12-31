import Foundation
import Darwin

enum Privilege {
    private static let extraEnvAllowlist: Set<String> = [
        "DYLD_LIBRARY_PATH",
        "DYLD_FALLBACK_LIBRARY_PATH"
    ]

    /// 这些命令的子进程不应看到 Homebrew sbin（其中的 mount_ntfs 会强制走 ntfs-3g）。
    private static let systemPathCommands: Set<String> = [
        "diskutil", "umount", "mount", "mkdir", "rmdir", "gpt"
    ]

    static func sudo(
        _ args: [String],
        password: String,
        timeout: TimeInterval = 30,
        extraEnv: [String: String] = [:]
    ) async throws -> ShellResult {
        if password.isEmpty { throw AppError.emptyPassword }
        let executable = Shell.trustedExecutable("/usr/bin/sudo") ?? "/usr/bin/sudo"
        let arguments = try validatedArguments(args)
        let wrapped = try wrap(arguments, extraEnv: extraEnv)

        var input = Data(password.utf8)
        input.append(0x0A)
        defer { input.resetBytes(in: input.indices) }
        let result = try await Shell.run(
            executable, ["-S"] + wrapped, timeout: timeout,
            env: environment(for: arguments.first ?? ""),
            standardInput: input, interruptOnCancel: false
        )
        guard !result.ok else { return result }
        let combined = result.stderr + " " + result.stdout
        if PasswordError.isIncorrect(combined) { throw AppError.incorrectPassword }
        if FuseLibrary.isMissingLibraryError(combined) { throw AppError.macfuseMissing }
        if NTFSMountIssue.isUnclean(combined) { throw AppError.uncleanVolume }
        let message = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        throw AppError.failed(message.isEmpty ? "退出码 \(result.status)" : message)
    }

    private static func validatedArguments(_ args: [String]) throws -> [String] {
        guard let command = args.first else { return args }
        // sudo -v is a validation probe and has no executable argument.
        if command.hasPrefix("-") { return args }
        guard let executable = Shell.trustedExecutable(command) else {
            throw AppError.missingTool("不受信任或不存在的特权命令: \(command)")
        }
        return [executable] + args.dropFirst()
    }

    /// sudo 会丢掉 DYLD_*；用 /usr/bin/env 在提权后再注入。
    private static func wrap(_ arguments: [String], extraEnv: [String: String]) throws -> [String] {
        guard !extraEnv.isEmpty else { return arguments }
        var assignments: [String] = []
        for (key, value) in extraEnv {
            guard extraEnvAllowlist.contains(key) else {
                throw AppError.failed("不受信任的环境变量: \(key)")
            }
            guard value.hasPrefix("/"), !value.contains("\0"), !value.contains("\n") else {
                throw AppError.failed("不受信任的库路径")
            }
            assignments.append("\(key)=\(value)")
        }
        let env = Shell.trustedExecutable("/usr/bin/env") ?? "/usr/bin/env"
        return [env] + assignments + arguments
    }

    private static func environment(for executable: String) -> [String: String] {
        var env = Shell.environment
        env["SUDO_PROMPT"] = ""
        let name = URL(fileURLWithPath: executable).lastPathComponent
        if systemPathCommands.contains(name) {
            env["PATH"] = Shell.systemPath.joined(separator: ":")
        }
        return env
    }
}
