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
        .library(name: "FileWalker", targets: ["FileWalker"])
    ],
    targets: [
        .target(name: "CleanCore", swiftSettings: strictSettings),
        .target(name: "FileWalker", swiftSettings: strictSettings),
        .executableTarget(name: "walker-bench", dependencies: ["FileWalker"], swiftSettings: strictSettings),
        .testTarget(name: "CleanCoreTests", dependencies: ["CleanCore"], swiftSettings: strictSettings),
        .testTarget(name: "FileWalkerTests", dependencies: ["FileWalker"], swiftSettings: strictSettings),
        .testTarget(name: "LocalizationTests", resources: [.process("Resources")], swiftSettings: strictSettings)
    ]
)
