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
    case failed(String)
    case coded(String)

    var code: String? {
        if case .coded(let value) = self { return value }
        return nil
    }
}

extension AppError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .cancelled: return L10n.t("messages.passwordDialog.userCancelled")
        case .emptyPassword: return L10n.t("messages.passwordDialog.passwordEmpty")
        case .incorrectPassword: return L10n.t("messages.passwordError")
        case .passwordRequestInProgress: return "已有密码验证请求正在等待处理"
        case .timeout(let message): return message
        case .mountTimeout(let seconds):
            return L10n.t("messages.mountTimeout.summary", ["seconds": String(seconds)])
        case .missingTool(let name): return name
        case .macfuseMissing: return L10n.t("messages.macfuseMissing")
        case .ntfs3gMissing: return "未找到 ntfs-3g，请先安装依赖"
        case .fsKitRequiresMacOS15_4: return "FSKit 数据面需要 macOS 15.4 或更高版本；当前系统不会自动降级到 ntfs-3g"
        case .fsKitUnavailable: return "FSKit 数据面当前不可用（扩展未安装或未启用）；如需兼容挂载，请在设置中明确选择 ntfs-3g 兼容后端"
        case .ntfs3gCompatibilityNotSelected: return "此操作依赖 ntfs-3g 兼容后端；请在设置中明确选择该后端后重试"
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
