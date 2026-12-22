import Foundation
import Security

/// 管理员密码的唯一入口：本次进程可记住，退出即丢。
/// 旧版写入登录钥匙串的条目只删不读，避免 ad-hoc 签名反复弹窗。
enum AdminPassword {
    static let presenceDidChange = Notification.Name("AdminPassword.presenceDidChange")

    static var hasRememberedPassword: Bool { PasswordMemory.hasPassword }

    static func remembered() -> String? {
        PasswordMemory.read()
    }

    static func remember(_ password: String) {
        PasswordMemory.remember(password)
        LoginKeychainResidue.delete()
    }

    static func forget() {
        PasswordMemory.forget()
        LoginKeychainResidue.delete()
    }
}

enum PasswordMemory {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var memory: String?

    static var hasPassword: Bool {
        lock.withLock { memory?.isEmpty == false }
    }

    static func read() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return memory
    }

    static func remember(_ password: String) {
        store(password)
    }

    static func forget() {
        store(nil)
    }

    private static func store(_ password: String?) {
        let changed = lock.withLock {
            let hadPassword = memory?.isEmpty == false
            memory = password
            return hadPassword != (password?.isEmpty == false)
        }
        // 解锁后只通知有无变化，观察者可安全查询当前状态。
        if changed {
            NotificationCenter.default.post(name: AdminPassword.presenceDidChange, object: nil)
        }
    }
}

enum LoginKeychainResidue {
    private static let service = appId

    static func delete() {
        guard !NigateProfile.current.isFresh else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: service
        ]
        SecItemDelete(query as CFDictionary)
    }
}
