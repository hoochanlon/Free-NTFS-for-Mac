import Foundation
import PackagePlugin

@main
struct NoHoverTooltips: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) throws -> [Command] {
        guard let target = target as? SwiftSourceModuleTarget else { return [] }
        let sources = target.sourceFiles(withSuffix: "swift").map(\.url)
        let check = context.package.directoryURL.appending(path: "macos/Scripts/CheckHoverTooltips.swift")
        let work = context.pluginWorkDirectoryURL
        let stamp = work.appending(path: "NoHoverTooltips.generated.swift")
        // 使用当前工具链随附的解析器，不给应用本身引入 SwiftSyntax 依赖。
        let swift = try context.tool(named: "swift").url
        let host = swift.deletingLastPathComponent().deletingLastPathComponent().appending(path: "lib/swift/host")
        return [.buildCommand(
            displayName: "检查 Nigate 悬停提示",
            executable: swift,
            arguments: ["-I", host.path, "-L", host.path, "-module-cache-path", work.appending(path: "cache").path,
                        check.path, stamp.path] + sources.map(\.path),
            inputFiles: [check] + sources,
            outputFiles: [stamp]
        )]
    }
}
