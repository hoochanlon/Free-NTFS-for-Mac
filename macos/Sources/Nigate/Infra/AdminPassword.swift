import CryptoKit
import Foundation
import os
import Security

/// 钥匙串可能需要系统授权，串行在主线程外访问。临时配置根本不连接钥匙串。
actor AdminPassword {
    static let presenceDidChange = Notification.Name("AdminPassword.presenceDidChange")
    private let keychain: (any PasswordKeychain)?

    init(isFresh: Bool = NigateProfile.current.isFresh, keychain: any PasswordKeychain = LoginKeychain()) {
        self.keychain = isFresh ? nil : keychain
    }

    func hasPermanentPassword() -> Bool { keychain?.hasItem() ?? false }
    func readPermanent() throws -> String? { try keychain?.read() }

    func savePermanent(_ password: String) throws {
        guard let keychain, !password.isEmpty else { throw AppError.cancelled }
        try keychain.save(password)
    }

    func deletePermanent() throws { try keychain?.delete() }
}

protocol PasswordKeychain: Sendable {
    func hasItem() -> Bool
    func read() throws -> String?
    func save(_ password: String) throws
    func delete() throws
}

/// 使用 macOS 登录钥匙串和默认访问控制。独立服务名与旧版只删不读的条目隔离。
struct LoginKeychain: PasswordKeychain {
    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "\(appId).admin-password.v2",
         kSecAttrAccount as String: NSUserName()]
    }

    private func check(_ status: OSStatus) throws {
        if status == errSecUserCanceled { throw AppError.cancelled }
        guard status == errSecSuccess else { throw AppError.userMessage(L10n.t("settings.passwordKeychainError")) }
    }

    func hasItem() -> Bool {
        // 只查询存在性，不取密码。权限不明时仍允许用户尝试「忘记」。
        SecItemCopyMatching(query as CFDictionary, nil) != errSecItemNotFound
    }

    func read() throws -> String? {
        var lookup = query
        lookup[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(lookup as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        guard var bytes = result as? Data else { throw AppError.userMessage(L10n.t("settings.passwordKeychainError")) }
        result = nil
        defer { bytes.resetBytes(in: bytes.indices) }
        guard let value = String(data: bytes, encoding: .utf8), !value.isEmpty else {
            throw AppError.userMessage(L10n.t("settings.passwordKeychainError"))
        }
        return value
    }

    func save(_ password: String) throws {
        var bytes = Data(password.utf8)
        defer { bytes.resetBytes(in: bytes.indices) }
        var item = query
        item[kSecAttrLabel as String] = "Nigate"
        item[kSecValueData as String] = bytes
        let status = SecItemAdd(item as CFDictionary, nil)
        if status == errSecDuplicateItem {
            try check(SecItemUpdate(query as CFDictionary, [kSecValueData as String: bytes] as CFDictionary))
        } else {
            try check(status)
        }
    }

    func delete() throws {
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }
}

/// 只缓存密文和本次记住所用的随机密钥，丢弃缓存时一并释放密钥。
struct PasswordCache {
    private struct Entry {
        let key: SymmetricKey
        let sealed: AES.GCM.SealedBox
    }

    private var entry: Entry?
    var hasEntry: Bool { entry != nil }

    mutating func remember(_ password: String) {
        entry = nil
        guard !password.isEmpty else { return }
        let key = SymmetricKey(size: .bits256)
        var bytes = Data(password.utf8)
        defer { bytes.resetBytes(in: bytes.indices) }
        guard let sealed = try? AES.GCM.seal(bytes, using: key) else { return }
        entry = Entry(key: key, sealed: sealed)
    }

    mutating func read() -> String? {
        guard let current = entry else { return nil }
        guard var bytes = try? AES.GCM.open(current.sealed, using: current.key) else {
            entry = nil
            return nil
        }
        defer { bytes.resetBytes(in: bytes.indices) }
        return String(decoding: bytes, as: UTF8.self)
    }
}

enum PasswordMemory {
    private static let state = OSAllocatedUnfairLock(initialState: PasswordCache())

    static var hasPassword: Bool { state.withLock { $0.hasEntry } }

    static func read() -> String? {
        access { $0.read() }
    }

    static func remember(_ password: String) {
        access { $0.remember(password) }
    }

    static func forget() {
        access { $0 = PasswordCache() }
    }

    private static func access<T: Sendable>(_ action: @Sendable (inout PasswordCache) -> T) -> T {
        let (result, changed) = state.withLock { cache in
            let hadEntry = cache.hasEntry
            let result = action(&cache)
            return (result, hadEntry != cache.hasEntry)
        }
        // 解锁后只通知有无变化，观察者可安全查询当前状态。
        if changed {
            NotificationCenter.default.post(name: AdminPassword.presenceDidChange, object: nil)
        }
        return result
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
