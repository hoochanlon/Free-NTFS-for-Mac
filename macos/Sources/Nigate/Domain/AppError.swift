import Foundation

enum AppError: Error, Sendable {
    case cancelled
    case emptyPassword
    case incorrectPassword
    case passwordRequestInProgress
    case timeout(String)
    case mountTimeout(seconds: Int)
    case missingTool(String)
    case macfuseMissing
    case ntfs3gMissing
    case fsKitRequiresMacOS15_4
    case fsKitUnavailable
    case ntfs3gCompatibilityNotSelected
    case invalidPath
    case invalidName
    case formatNotAllowed
    case uncleanVolume
    case unmountNotPermitted
    /// 已本地化、可直接呈现的说明。failed 和 coded 可能含命令输出，仅用于诊断与分类。
    case userMessage(String)
    case failed(String)
    case coded(String)
}

extension AppError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .cancelled: return L10n.t("messages.passwordDialog.userCancelled")
        case .emptyPassword: return L10n.t("messages.passwordDialog.passwordEmpty")
        case .incorrectPassword: return L10n.t("messages.passwordError")
        case .passwordRequestInProgress: return L10n.t("errors.passwordPending")
        case .timeout(let message): return message
        case .mountTimeout(let seconds):
            return L10n.t("messages.mountTimeout.summary", ["seconds": String(seconds)])
        case .missingTool: return L10n.t("errors.tool")
        case .macfuseMissing: return L10n.t("messages.macfuseMissing") + "\n" + FuseLibrary.installName
        case .ntfs3gMissing: return L10n.t("errors.ntfs3gMissing")
        case .fsKitRequiresMacOS15_4: return L10n.t("errors.fsKitVersion")
        case .fsKitUnavailable: return L10n.t("dependencies.fsKit.diagnosticUnavailable")
        case .ntfs3gCompatibilityNotSelected: return L10n.t("errors.compatibility")
        case .userMessage(let message): return message
        case .invalidPath: return L10n.t("messages.repairDeviceUnavailable")
        case .invalidName: return L10n.t("messages.renameInvalidName")
        case .formatNotAllowed: return L10n.t("messages.formatNotAllowed")
        case .uncleanVolume: return L10n.t("messages.mountUnclean")
        case .unmountNotPermitted: return L10n.t("messages.unmountNotPermitted")
        case .failed(let message): return message
        case .coded(let code): return code
        }
    }
}

enum PasswordError {
    static func isIncorrect(_ message: String) -> Bool {
        let n = message.lowercased()
        return [
            "密码错误", "密码不正确", "password is incorrect", "sorry, try again",
            "incorrect password", "wrong password", "authentication failure",
            "authentication failed", "password is required",
            "パスワードが間違っています"
        ].contains { n.contains($0.lowercased()) }
    }

    static func isCancelled(_ message: String) -> Bool {
        let n = message.lowercased()
        return ["user canceled", "user cancelled", "用户取消", "キャンセル", "cancel"].contains { n.contains($0) }
    }
}
