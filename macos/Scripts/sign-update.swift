// swift macos/Scripts/sign-update.swift init   # 只输出公钥；私钥保存在发布机登录钥匙串
// swift macos/Scripts/sign-update.swift sign <DMG> <Base64 公钥>
import CryptoKit
import Foundation
import Security

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func signingKey(create: Bool) throws -> Curve25519.Signing.PrivateKey {
    let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "io.hoochanlon.github.update-signing",
        kSecAttrAccount as String: "Nigate Ed25519"
    ]
    var lookup = query
    lookup[kSecReturnData as String] = true
    var item: CFTypeRef?
    let status = SecItemCopyMatching(lookup as CFDictionary, &item)
    if status == errSecSuccess, let data = item as? Data {
        return try Curve25519.Signing.PrivateKey(rawRepresentation: data)
    }
    guard create, status == errSecItemNotFound else { fail("无法读取发布机的签名密钥（\(status)）。") }
    let key = Curve25519.Signing.PrivateKey()
    var record = query
    record[kSecValueData as String] = key.rawRepresentation
    record[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    let saved = SecItemAdd(record as CFDictionary, nil)
    guard saved == errSecSuccess else { fail("无法将发布密钥保存到钥匙串（\(saved)）。") }
    return key
}

func sign(_ dmg: URL, expected: String) throws {
    let key = try signingKey(create: false)
    guard key.publicKey.rawRepresentation.base64EncodedString() == expected else {
        fail("发布密钥与 UpdatePublicKey 不匹配，已停止签名。")
    }
    let input = try FileHandle(forReadingFrom: dmg)
    defer { try? input.close() }
    var hash = SHA256()
    while let data = try input.read(upToCount: 1024 * 1024), !data.isEmpty { hash.update(data: data) }
    let digest = hash.finalize().map { String(format: "%02x", $0) }.joined()
    let message = Data("\(dmg.lastPathComponent)\n\(digest)".utf8)
    let signature = try key.signature(for: message)
    guard key.publicKey.isValidSignature(signature, for: message) else { fail("发布签名自检失败。") }
    try signature.write(to: dmg.appendingPathExtension("sig"), options: .atomic)
}

do {
    let args = CommandLine.arguments
    if args.count == 2, args[1] == "init" {
        print(try signingKey(create: true).publicKey.rawRepresentation.base64EncodedString())
    } else if args.count == 4, args[1] == "sign", args[2].hasSuffix(".dmg") {
        try sign(URL(fileURLWithPath: args[2]), expected: args[3])
    } else {
        fail("Usage: swift macos/Scripts/sign-update.swift init | sign <DMG> <public key>")
    }
} catch {
    fail("更新签名失败：\(error.localizedDescription)")
}
