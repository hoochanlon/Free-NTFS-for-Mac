import Foundation
import XCTest

enum TestPaths {
    // 以 SwiftPM 清单定位项目，测试文件可在任意层级的子目录中运行。
    private static let packageRoot: URL? = {
        var directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while directory.pathComponents.count > 1 {
            let manifest = directory.appendingPathComponent("Package.swift")
            if FileManager.default.fileExists(atPath: manifest.path) { return directory }
            directory.deleteLastPathComponent()
        }
        return nil
    }()

    static var macOS: URL {
        get throws {
            let root = try XCTUnwrap(packageRoot, "无法从 \(#filePath) 向上找到 Package.swift")
            return root.appendingPathComponent("macos", isDirectory: true)
        }
    }
}
