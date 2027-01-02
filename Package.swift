// swift-tools-version: 6.0
import PackageDescription

let homebrewPrefix = "/opt/homebrew"
let homebrewInclude = "\(homebrewPrefix)/include"
let ntfsStatic = "\(homebrewPrefix)/lib/libntfs-3g.a"
let intlStatic = "\(homebrewPrefix)/opt/gettext/lib/libintl.a"

let package = Package(
    name: "Nigate",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        // SwiftPM 不能让两个产品别名重复引用带资源的目标；使用小写产品名支持 `swift run nigate`。
        .executable(name: "nigate", targets: ["Nigate"]),
        .executable(name: "NigateMountHelper", targets: ["NigateMountHelper"]),
        .executable(name: "NigateFSKitExtension", targets: ["NigateFSKitExtension"]),
        .library(name: "NigateFSKitCore", targets: ["NigateFSKitCore"]),
        .library(name: "NigateNTFSEngine", targets: ["NigateNTFSEngine"])
    ],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", from: "0.9.21")
    ],
    targets: [
        .target(
            name: "NigateFSKitCore",
            path: "macos/Sources/NigateFSKitCore"
        ),
        .target(
            name: "NigateNTFSEngine",
            path: "macos/Sources/NigateNTFSEngine",
            publicHeadersPath: "include",
            cSettings: [
                .unsafeFlags([
                    "-I\(homebrewInclude)"
                ])
            ]
        ),
        .executableTarget(
            name: "NigateFSKitExtension",
            dependencies: [
                "NigateFSKitCore",
                "NigateNTFSEngine"
            ],
            path: "macos/Sources/NigateFSKitExtension",
            exclude: [
                "NigateFSKitExtension.entitlements",
                "NigateFSKitExtension-local.entitlements",
                "NigateFSKitExtension-Bridging-Header.h"
            ],
            resources: [
                .copy("Resources")
            ],
            linkerSettings: [
                .linkedFramework("FSKit"),
                .linkedFramework("CoreFoundation"),
                .linkedLibrary("iconv"),
                .unsafeFlags([
                    ntfsStatic,
                    intlStatic
                ])
            ]
        ),
        .target(name: "NigateMountIPC", path: "macos/Sources/NigateMountIPC"),
        .executableTarget(
            name: "NigateMountHelper", dependencies: ["NigateMountIPC"],
            path: "macos/Sources/NigateMountHelper"
        ),
        .executableTarget(
            name: "Nigate",
            dependencies: ["NigateFSKitCore", "NigateMountIPC", "ZIPFoundation"],
            path: "macos/Sources/Nigate",
            exclude: [
                "Nigate.entitlements"
            ],
            resources: [
                .copy("../../BuildConfig.plist"),
                .copy("Resources/AppIcons"),
                .copy("Resources/Icons"),
                .copy("Resources/Badges"),
                .copy("Resources/Flags"),
                .copy("Resources/About"),
                .copy("Resources/Support"),
                .copy("Resources/Wallpapers"),
                .copy("Resources/Locales"),
                .copy("Resources/Help")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreServices"),
                .linkedFramework("DiskArbitration"),
                .linkedFramework("IOKit"),
                .linkedFramework("Security"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("FSKit"),
                // swift run 直接启动可执行文件，没有 .app 的 Contents/Info.plist。
                // 让 AppKit 在创建系统文件选择器前就能识别支持的语言。
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", Context.packageDirectory + "/macos/Info.plist"
                ], .when(platforms: [.macOS]))
            ],
            // 主应用统一禁止悬停文字气泡，包括今后新增的界面；不限制图片 alt 和无障碍说明。
            plugins: [.plugin(name: "NoHoverTooltips")]
        ),
        .plugin(
            name: "NoHoverTooltips",
            capability: .buildTool(),
            path: "macos/Plugins/NoHoverTooltips"
        ),
        .testTarget(
            name: "NigateTests",
            dependencies: ["Nigate", "NigateFSKitCore", "NigateMountIPC", "ZIPFoundation"],
            path: "Tests/NigateTests"
        )
    ]
)
