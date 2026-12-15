import Darwin
import Foundation
import SystemTools
import Testing
@testable import CleanCore
@testable import Scanners

final class ScanSandbox: Sendable {
    let root: URL
    let home: URL

    init() throws {
        let base = FileManager.default.temporaryDirectory.appending(path: "ScannersTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        let resolved = try #require(realpath(base.path(percentEncoded: false), nil))
        defer { free(resolved) }
        root = URL(filePath: String(cString: resolved), directoryHint: .isDirectory)
        home = root.appending(path: "Users/me", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    deinit {
        let enumerator = FileManager.default.enumerator(atPath: root.path(percentEncoded: false))
        while let relative = enumerator?.nextObject() as? String {
            chmod(root.appending(path: relative).path(percentEncoded: false), 0o755)
        }
        try? FileManager.default.removeItem(at: root)
    }

    func home(_ relativePath: String) -> URL {
        home.appending(path: relativePath)
    }

    func url(_ relativePath: String) -> URL {
        root.appending(path: relativePath)
    }

    @discardableResult
    func file(_ url: URL, size: Int = 8_192, modified: Date? = nil) throws -> URL {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 3, count: size).write(to: url)
        if let modified {
            try setModified(url, modified)
        }
        return url
    }

    @discardableResult
    func file(_ relativePath: String, size: Int = 8_192, modified: Date? = nil) throws -> URL {
        try file(home(relativePath), size: size, modified: modified)
    }

    @discardableResult
    func folder(_ relativePath: String) throws -> URL {
        let url = home(relativePath)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func symlink(_ relativePath: String, to destination: URL) throws {
        let url = home(relativePath)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: url, withDestinationURL: destination)
    }

    func setModified(_ url: URL, _ date: Date) throws {
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path(percentEncoded: false))
    }

    func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    @discardableResult
    func app(_ relativePath: String, identifier: String, name: String? = nil, version: String = "1.0") throws -> URL {
        let url = root.appending(path: relativePath, directoryHint: .isDirectory)
        var info: [String: Any] = ["CFBundleIdentifier": identifier, "CFBundleShortVersionString": version]
        if let name {
            info["CFBundleName"] = name
        }
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try file(url.appending(path: "Contents/Info.plist"), size: 0)
        try data.write(to: url.appending(path: "Contents/Info.plist"))
        try file(url.appending(path: "Contents/MacOS/\(url.deletingPathExtension().lastPathComponent)"), size: 4_096)
        return url
    }

    var environment: GuardEnvironment {
        GuardEnvironment(
            homeDirectory: home,
            usersDirectory: root.appending(path: "Users", directoryHint: .isDirectory),
            appBundle: root.appending(path: "Applications/MacClean.app", directoryHint: .isDirectory),
            bundleIdentifier: "local.macclean",
            temporaryDirectories: [root]
        )
    }

    func policy() throws -> RemovalPolicy {
        RemovalPolicy(
            pathGuard: PathGuard(environment: environment),
            protectedItems: try ProtectedItemsStore(fileURL: url("protected-items.json"))
        )
    }

    func context(
        openApps: OpenApps = .none,
        installedApps: [InstalledApp] = [],
        processes: ProcessSnapshot = .empty,
        tools: DeveloperTools = DeveloperTools(git: nil, simctl: nil),
        runner: any ToolRunning = ToolRunner(),
        policy: RemovalPolicy? = nil,
        now: Date = .now
    ) throws -> JunkScanContext {
        let policy = try policy ?? self.policy()
        return JunkScanContext(
            openApps: openApps,
            installedApps: installedApps,
            processes: processes,
            tools: tools,
            runner: runner,
            isVisible: { policy.screen($0) == nil },
            now: now
        )
    }

    func scan(_ category: JunkCategory, in context: JunkScanContext) async -> JunkCategoryResult {
        await SystemJunkScanner(locations: JunkLocations(home: home), context: context).scan(category)
    }
}

extension JunkCategoryResult {
    func item(named name: String) -> JunkItem? {
        items.first { $0.url.lastPathComponent == name }
    }

    var names: Set<String> {
        Set(items.map(\.url.lastPathComponent))
    }
}
