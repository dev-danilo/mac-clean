import Darwin
import Foundation
import Testing
@testable import CleanCore

final class Sandbox: Sendable {
    static let bundleIdentifier = "local.macclean"

    let root: URL
    let home: URL
    let environment: GuardEnvironment

    init() throws {
        let base = FileManager.default.temporaryDirectory.appending(path: "MacCleanTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        let resolved = try #require(realpath(base.path(percentEncoded: false), nil))
        defer { free(resolved) }
        root = URL(filePath: String(cString: resolved), directoryHint: .isDirectory)
        home = root.appending(path: "Users/me", directoryHint: .isDirectory)
        environment = GuardEnvironment(
            homeDirectory: home,
            usersDirectory: root.appending(path: "Users", directoryHint: .isDirectory),
            appBundle: root.appending(path: "Applications/MacClean.app", directoryHint: .isDirectory),
            bundleIdentifier: Self.bundleIdentifier,
            temporaryDirectories: [root]
        )
        for folder in [
            "Library/Caches/com.example.app", "Library/Keychains", "Library/Mail/V10",
            "Library/Containers/com.apple.mail/Data/Library/Mail Downloads", "Documents", "Downloads", ".Trash"
        ] {
            try FileManager.default.createDirectory(at: home.appending(path: folder), withIntermediateDirectories: true)
        }
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    var userTrash: URL {
        home.appending(path: ".Trash", directoryHint: .isDirectory)
    }

    var protectedItemsFile: URL {
        home.appending(path: "Library/Application Support/\(Self.bundleIdentifier)/protected-items.json")
    }

    func url(_ relativePath: String) -> URL {
        root.appending(path: relativePath)
    }

    func home(_ relativePath: String) -> URL {
        relativePath.isEmpty ? home : home.appending(path: relativePath)
    }

    @discardableResult
    func makeFile(_ url: URL, size: Int = 16) throws -> URL {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 7, count: size).write(to: url)
        return url
    }

    @discardableResult
    func makeFolder(_ url: URL) throws -> URL {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @discardableResult
    func makeSymlink(_ url: URL, to destination: URL) throws -> URL {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: url, withDestinationURL: destination)
        return url
    }

    func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    func pathGuard(_ inspector: FakeInspector = FakeInspector()) -> PathGuard {
        PathGuard(environment: environment, inspector: inspector)
    }

    func policy(_ inspector: FakeInspector = FakeInspector()) throws -> RemovalPolicy {
        RemovalPolicy(pathGuard: pathGuard(inspector), protectedItems: try ProtectedItemsStore(fileURL: protectedItemsFile))
    }
}
