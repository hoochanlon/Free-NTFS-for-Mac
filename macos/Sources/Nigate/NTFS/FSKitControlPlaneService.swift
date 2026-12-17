import Foundation
import NigateFSKitCore
import Security

#if canImport(FSKit)
import FSKit
#endif

/// FSClient 可能只返回 Apple 模块。pluginkit 可以补充注册与选举证据，
/// 但两者都不能替代已注册扩展自身的代码签名。
enum FSKitControlPlaneService {
    static let extensionPoint = "com.apple.fskit.fsmodule"
    static let moduleEntitlement = "com.apple.developer.fskit.fsmodule"

    static func probe(
        version: NigateSystemVersion = NigateSystemVersion(ProcessInfo.processInfo.operatingSystemVersion),
        extensionExcluded: Bool = Bundle.main.object(forInfoDictionaryKey: "NigateFSKitExcluded") as? Bool == true
    ) async -> NigateFSKitControlPlaneState {
        guard NigateFSKit.isSupported(version) else {
            return .unsupportedSystem(version)
        }
        // 默认包不提供扩展，不能把其他副本或旧版本的注册记录当作本版本的能力。
        if extensionExcluded {
            return NigateFSKitControlPlaneState(
                systemSupported: true, extensionInstalled: false, extensionEnabled: false,
                diagnostic: .extensionNotBundled
            )
        }

        let plugin = await PluginKitProbe.lookup(moduleIdentifier: NigateFSKit.moduleIdentifier)
        let client = await FSClientProbe.lookup(moduleIdentifier: NigateFSKit.moduleIdentifier)
        let bundledExtension = Bundle.main.bundleURL
            .appendingPathComponent("Contents/Extensions/NigateFSKitExtension.appex")
        return evaluate(client: client, plugin: plugin, bundledExtension: bundledExtension, checkSignature: checkSignature)
    }

    static func evaluate(
        client: FSClientMatch?, plugin: PluginKitMatch?, bundledExtension: URL? = nil,
        checkSignature: (URL) -> Bool?
    ) -> NigateFSKitControlPlaneState {
        guard client != nil || plugin != nil else {
            // 包内副本只能解释缺少授权，不能用来证明系统已注册或启用了扩展。
            let missing = bundledExtension.flatMap(checkSignature) == false
            return NigateFSKitControlPlaneState(
                systemSupported: true, extensionInstalled: false, extensionEnabled: false,
                hasModuleEntitlement: missing ? false : nil,
                diagnostic: missing ? .moduleEntitlementMissing : .extensionNotRegistered
            )
        }

        let election = plugin?.election ?? (client?.isEnabled == true ? .use : .ignore)
        let enabled = client?.isEnabled != false && election != .ignore && election != .superseded
        // 两个来源若指向不同副本，不能拿其中一个的授权证明另一个可用。
        let urls = [client?.url, plugin?.url].compactMap { $0 }
        var entitlement: Bool?
        if client?.ambiguous != true, election != .unknown, let url = urls.first, urls.allSatisfy({
            $0.isFileURL && ($0.host ?? "").isEmpty && $0.pathExtension == "appex"
                && $0.resolvingSymlinksInPath().path == url.resolvingSymlinksInPath().path
        }) {
            entitlement = checkSignature(url)
        }

        let diagnostic: NigateFSKitControlPlaneDiagnostic?
        // 即使扩展同时被停用，也优先告知用户：仅启用无法补上已知缺失的授权。
        if entitlement == false {
            diagnostic = .moduleEntitlementMissing
        } else if !enabled {
            diagnostic = .extensionDisabled
        } else {
            diagnostic = entitlement == nil ? .moduleSignatureUnverified : nil
        }
        return NigateFSKitControlPlaneState(
            systemSupported: true,
            extensionInstalled: true,
            extensionEnabled: enabled,
            hasModuleEntitlement: entitlement,
            moduleURL: client?.url?.absoluteString ?? plugin?.url?.path,
            election: election,
            source: client == nil ? .pluginKit : (plugin == nil ? .fsClient : .combined),
            diagnostic: diagnostic
        )
    }

    private static func checkSignature(_ url: URL) -> Bool? {
        var code: SecStaticCode?
        var info: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, [], nil) == errSecSuccess,
              SecCodeCopySigningInformation(code, flags, &info) == errSecSuccess,
              let info = info as? [String: Any] else { return nil }
        return signedModuleEntitlement(in: info)
    }

    static func signedModuleEntitlement(in info: [String: Any]) -> Bool? {
        guard info[kSecCodeInfoIdentifier as String] as? String == NigateFSKit.moduleIdentifier,
              let plist = info[kSecCodeInfoPList as String] as? [String: Any],
              plist["CFBundleIdentifier"] as? String == NigateFSKit.moduleIdentifier,
              let attributes = plist["EXAppExtensionAttributes"] as? [String: Any],
              attributes["EXExtensionPointIdentifier"] as? String == extensionPoint,
              attributes["FSShortName"] as? String == NigateFSKit.shortName,
              let entitlements = info[kSecCodeInfoEntitlementsDict as String] as? [String: Any] else { return nil }
        guard let value = entitlements[moduleEntitlement] else { return false }
        // NSNumber(1) 也能桥接成 Bool，只接受签名中的布尔 true。
        guard CFGetTypeID(value as CFTypeRef) == CFBooleanGetTypeID() else { return nil }
        return value as? Bool
    }
}

struct PluginKitMatch: Sendable {
    var election: NigateFSKitExtensionElection
    var url: URL?
}

enum PluginKitProbe {
    static func lookup(moduleIdentifier: String) async -> PluginKitMatch? {
        await Task.detached(priority: .utility) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
            process.arguments = [
                "-m",
                "-v",
                "-p", FSKitControlPlaneService.extensionPoint,
                "-i", moduleIdentifier
            ]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
            } catch {
                return nil
            }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0, let text = String(data: data, encoding: .utf8) else {
                return nil
            }
            return parse(text, moduleIdentifier: moduleIdentifier)
        }.value
    }

    static func parse(_ text: String, moduleIdentifier: String) -> PluginKitMatch? {
        var result: PluginKitMatch?
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let election: NigateFSKitExtensionElection
            switch line.first {
            case "+": election = .use
            case "-": election = .ignore
            case "!": election = .debugger
            case "=": election = .superseded
            case "?": election = .unknown
            default: election = .defaulted
            }
            let fields = line.dropFirst(election == .defaulted ? 0 : 1)
                .split(separator: "\t").map { $0.trimmingCharacters(in: .whitespaces) }
            guard let name = fields.first,
                  name == moduleIdentifier || name.hasPrefix(moduleIdentifier + "(") else { continue }
            // -v 的最后一列为绝对路径，应用名可能包含空格。
            let path = fields.last ?? ""
            let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : nil
            if result != nil { return PluginKitMatch(election: .unknown, url: nil) }
            result = PluginKitMatch(election: election, url: url)
        }
        return result
    }
}

struct FSClientMatch: Sendable {
    var isEnabled: Bool
    var url: URL?
    var ambiguous = false
}

private enum FSClientProbe {
    static func lookup(moduleIdentifier: String) async -> FSClientMatch? {
        if #available(macOS 15.4, *) {
            #if canImport(FSKit)
            do {
                let modules = try await FSClient.shared.installedExtensions
                let matches = modules.filter { $0.bundleIdentifier == moduleIdentifier }
                guard let match = matches.first else { return nil }
                guard matches.count == 1 else {
                    return FSClientMatch(isEnabled: match.isEnabled, url: nil, ambiguous: true)
                }
                return FSClientMatch(isEnabled: match.isEnabled, url: match.url)
            } catch {
                return nil
            }
            #else
            return nil
            #endif
        }
        return nil
    }
}
