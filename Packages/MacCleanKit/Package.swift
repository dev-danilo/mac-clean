// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [
    .treatAllWarnings(as: .error)
]

let package = Package(
    name: "MacCleanKit",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "CleanCore", targets: ["CleanCore"])
    ],
    targets: [
        .target(name: "CleanCore", swiftSettings: strictSettings),
        .testTarget(name: "CleanCoreTests", dependencies: ["CleanCore"], swiftSettings: strictSettings)
    ]
)
