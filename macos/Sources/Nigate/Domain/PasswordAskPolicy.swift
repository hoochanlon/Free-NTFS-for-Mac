import Foundation

enum PasswordAskDecision: Equatable {
    case useRemembered(String)
    case prompt
}

/// 关闭记忆或未取得可用密码时始终弹窗，不在不同存储方式之间回退。
enum PasswordAskPolicy {
    static func decide(remember: Bool, remembered: @autoclosure () -> String?) -> PasswordAskDecision {
        guard remember, let remembered = remembered(), !remembered.isEmpty else { return .prompt }
        return .useRemembered(remembered)
    }
}
