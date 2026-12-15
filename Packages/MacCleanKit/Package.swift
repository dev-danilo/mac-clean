// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [
    .treatAllWarnings(as: .error)
]

let package = Package(
    name: "MacCleanKit",
    defaultLocalization: "en",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "CleanCore", targets: ["CleanCore"]),
        .library(name: "FileWalker", targets: ["FileWalker"]),
        .library(name: "Scanners", targets: ["Scanners"]),
        .library(name: "SystemTools", targets: ["SystemTools"]),
        .library(name: "SystemMonitor", targets: ["SystemMonitor"])
    ],
    targets: [
        .target(name: "SystemTools", swiftSettings: strictSettings),
        .target(name: "CleanCore", dependencies: ["SystemTools"], swiftSettings: strictSettings),
        .target(name: "SystemMonitor", swiftSettings: strictSettings),
        .target(name: "FileWalker", swiftSettings: strictSettings),
        .target(name: "Scanners", dependencies: ["SystemTools", "FileWalker"], swiftSettings: strictSettings),
        .executableTarget(name: "walker-bench", dependencies: ["FileWalker", "Scanners", "CleanCore", "SystemTools"], swiftSettings: strictSettings),
        .testTarget(name: "CleanCoreTests", dependencies: ["CleanCore", "SystemTools"], swiftSettings: strictSettings),
        .testTarget(name: "SystemMonitorTests", dependencies: ["SystemMonitor"], swiftSettings: strictSettings),
        .testTarget(name: "FileWalkerTests", dependencies: ["FileWalker"], swiftSettings: strictSettings),
        .testTarget(name: "ScannersTests", dependencies: ["Scanners", "CleanCore", "SystemTools"], swiftSettings: strictSettings),
        .testTarget(name: "LocalizationTests", resources: [.process("Resources")], swiftSettings: strictSettings)
    ]
)
