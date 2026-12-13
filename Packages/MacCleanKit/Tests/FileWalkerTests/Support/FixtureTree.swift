import Darwin
import Foundation
import Testing

final class FixtureTree: Sendable {
    let root: URL

    init() throws {
        let base = FileManager.default.temporaryDirectory.appending(path: "FileWalkerTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        let resolved = try #require(realpath(base.path(percentEncoded: false), nil))
        defer { free(resolved) }
        root = URL(filePath: String(cString: resolved), directoryHint: .isDirectory)
    }

    deinit {
        restorePermissions(root)
        try? FileManager.default.removeItem(at: root)
    }

    func url(_ relativePath: String) -> URL {
        root.appending(path: relativePath)
    }

    @discardableResult
    func file(_ relativePath: String, size: Int) throws -> URL {
        let url = url(relativePath)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 1, count: size).write(to: url)
        return url
    }

    @discardableResult
    func directory(_ relativePath: String) throws -> URL {
        let url = url(relativePath)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func symlink(_ relativePath: String, to destination: String) throws {
        try FileManager.default.createSymbolicLink(atPath: url(relativePath).path(percentEncoded: false), withDestinationPath: destination)
    }

    func hardLink(_ relativePath: String, to existing: String) throws {
        try FileManager.default.linkItem(at: url(existing), to: url(relativePath))
    }

    func allocatedSize(_ relativePath: String) -> UInt64 {
        var info = stat()
        lstat(url(relativePath).path(percentEncoded: false), &info)
        return UInt64(info.st_blocks) * 512
    }

    static func sample() throws -> FixtureTree {
        let tree = try FixtureTree()
        try tree.file("a.txt", size: 10)
        try tree.file("docs/report.pdf", size: 200_000)
        try tree.file("docs/old/notes.md", size: 5_000)
        try tree.file("cache/blob.bin", size: 1_500_000)
        try tree.file("Tool.app/Contents/MacOS/Tool", size: 300_000)
        try tree.file("Tool.app/Contents/Resources/icon.icns", size: 40_000)
        try tree.directory("empty")
        try tree.symlink("link-to-docs", to: "docs")
        try tree.symlink("loop", to: "loop")
        return tree
    }

    func expectedTotals(under relativePath: String = "") -> (items: Int, bytes: UInt64) {
        var items = 0
        var bytes = allocatedSize(relativePath)
        var seen = Set<UInt64>()
        let base = url(relativePath)
        let enumerator = FileManager.default.enumerator(atPath: base.path(percentEncoded: false))
        while let relative = enumerator?.nextObject() as? String {
            var info = stat()
            guard lstat(base.appending(path: relative).path(percentEncoded: false), &info) == 0 else { continue }
            items += 1
            let isFile = info.st_mode & S_IFMT == S_IFREG
            if isFile && info.st_nlink > 1 && !seen.insert(info.st_ino).inserted {
                continue
            }
            bytes += UInt64(info.st_blocks) * 512
        }
        return (items, bytes)
    }

    private func restorePermissions(_ url: URL) {
        chmod(url.path(percentEncoded: false), 0o755)
        let enumerator = FileManager.default.enumerator(atPath: url.path(percentEncoded: false))
        while let relative = enumerator?.nextObject() as? String {
            chmod(url.appending(path: relative).path(percentEncoded: false), 0o755)
        }
    }
}
