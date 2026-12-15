import Foundation
import Testing
@testable import Scanners

@Suite("Large & Old Files")
struct LargeFileTests {
    let sandbox: ScanSandbox
    let big = 300_000

    init() throws {
        sandbox = try ScanSandbox()
    }

    private func scan(floor: UInt64 = 100_000) async throws -> [LargeFile] {
        let home = sandbox.home
        let scanner = LargeFileScanner(
            root: home,
            floorBytes: floor,
            skippedFolders: [home.appending(path: "Library"), home.appending(path: ".Trash")]
        )
        return try await scanner.scan().files
    }

    private func names(_ files: [LargeFile]) -> Set<String> {
        Set(files.map(\.name))
    }

    @Test("Scope is the home folder without Library, the Trash, hidden items and apps")
    func scope() async throws {
        try sandbox.file("Movies/film.mov", size: big)
        try sandbox.file("Documents/deep/report.pdf", size: big)
        try sandbox.file("Library/Caches/huge.bin", size: big)
        try sandbox.file(".Trash/old.zip", size: big)
        try sandbox.file(".hidden/secret.bin", size: big)
        try sandbox.file(".dotfile.bin", size: big)
        try sandbox.file("Applications/Big.app/Contents/MacOS/Big", size: big)
        try sandbox.file("Downloads/small.txt", size: 1_000)

        let files = try await scan()

        #expect(names(files) == ["film.mov", "report.pdf"])
    }

    @Test("Packages count as one item with the summed size, and their contents do not appear")
    func packages() async throws {
        try sandbox.file("Pictures/Vacation.photoslibrary/a.jpg", size: 80_000)
        try sandbox.file("Pictures/Vacation.photoslibrary/b.jpg", size: 80_000)
        try sandbox.file("Pictures/Vacation.photoslibrary/c.jpg", size: 80_000)
        try sandbox.file("VMs/test.utm/disk.img", size: big)

        let files = try await scan()

        #expect(names(files) == ["Vacation.photoslibrary", "test.utm"])
        let library = try #require(files.first { $0.name == "Vacation.photoslibrary" })
        #expect(library.isPackage)
        #expect(library.size >= 240_000)
    }

    @Test("Symbolic links and folders do not appear")
    func linksAndFolders() async throws {
        let target = try sandbox.file("Movies/real.mov", size: big)
        try sandbox.symlink("Movies/link.mov", to: target)
        try sandbox.folder("Projects/empty")

        let files = try await scan()

        #expect(names(files) == ["real.mov"])
    }

    @Test("Kinds follow the type of the extension")
    func kinds() {
        #expect(FileKind.classify(pathExtension: "mov") == .video)
        #expect(FileKind.classify(pathExtension: "MP4") == .video)
        #expect(FileKind.classify(pathExtension: "mp3") == .audio)
        #expect(FileKind.classify(pathExtension: "png") == .image)
        #expect(FileKind.classify(pathExtension: "zip") == .archive)
        #expect(FileKind.classify(pathExtension: "dmg") == .diskImage)
        #expect(FileKind.classify(pathExtension: "iso") == .diskImage)
        #expect(FileKind.classify(pathExtension: "pdf") == .document)
        #expect(FileKind.classify(pathExtension: "") == .other)
        #expect(FileKind.classify(pathExtension: "zzqq") == .other)
    }

    @Test("Age is the most recent of last opened and last modified")
    func age() async throws {
        let old = Date.now.addingTimeInterval(-400 * 86_400)
        let url = try sandbox.file("Movies/old.mov", size: big, modified: old)
        var times = [timeval(tv_sec: Int(old.timeIntervalSince1970), tv_usec: 0), timeval(tv_sec: Int(old.timeIntervalSince1970), tv_usec: 0)]
        #expect(utimes(url.path(percentEncoded: false), &times) == 0)
        let recent = Date.now.addingTimeInterval(-2 * 86_400)
        try sandbox.file("Movies/recently-edited.mov", size: big, modified: recent)

        let files = try await scan()

        let oldFile = try #require(files.first { $0.name == "old.mov" })
        #expect(abs(oldFile.lastUsed.timeIntervalSince(old)) < 5)
        let edited = try #require(files.first { $0.name == "recently-edited.mov" })
        #expect(abs(edited.lastUsed.timeIntervalSinceNow) < 3 * 86_400)
    }

    @Test("Nothing is removed or changed by scanning")
    func scanningOnlyReads() async throws {
        try sandbox.file("Movies/film.mov", size: big)
        let before = try FileManager.default.subpathsOfDirectory(atPath: sandbox.root.path(percentEncoded: false)).sorted()

        _ = try await scan()

        let after = try FileManager.default.subpathsOfDirectory(atPath: sandbox.root.path(percentEncoded: false)).sorted()
        #expect(before == after)
    }
}

@Suite("Large & Old Files: filters")
struct LargeFileFilterTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func file(_ name: String, mb: UInt64, daysAgo: Int, kind: FileKind = .other) -> LargeFile {
        LargeFile(
            url: URL(filePath: "/Users/me/\(name)"),
            size: mb * 1_000_000,
            lastUsed: now.addingTimeInterval(TimeInterval(-daysAgo * 86_400)),
            kind: kind,
            isPackage: false
        )
    }

    private var files: [LargeFile] {
        [
            file("a.mov", mb: 900, daysAgo: 10, kind: .video),
            file("b.zip", mb: 150, daysAgo: 200, kind: .archive),
            file("c.dmg", mb: 60, daysAgo: 800, kind: .diskImage),
            file("d.pdf", mb: 120, daysAgo: 100, kind: .document)
        ]
    }

    @Test("The default minimum is 100 MB and filters are applied in memory")
    func minimum() {
        let filter = LargeFileFilter()
        #expect(filter.apply(to: files, now: now).map(\.name) == ["a.mov", "b.zip", "d.pdf"])
        var lower = filter
        lower.minimumBytes = 50_000_000
        #expect(lower.apply(to: files, now: now).count == 4)
    }

    @Test("Kind filter")
    func kind() {
        let filter = LargeFileFilter(minimumBytes: 0, kind: .archive)
        #expect(filter.apply(to: files, now: now).map(\.name) == ["b.zip"])
    }

    @Test("Age filter keeps only files not used for at least the period")
    func age() {
        #expect(LargeFileFilter(minimumBytes: 0, age: .threeMonths).apply(to: files, now: now).map(\.name) == ["b.zip", "d.pdf", "c.dmg"])
        #expect(LargeFileFilter(minimumBytes: 0, age: .sixMonths).apply(to: files, now: now).map(\.name) == ["b.zip", "c.dmg"])
        #expect(LargeFileFilter(minimumBytes: 0, age: .oneYear).apply(to: files, now: now).map(\.name) == ["c.dmg"])
    }

    @Test("Orders")
    func order() {
        #expect(LargeFileFilter(minimumBytes: 0, order: .mostForgottenFirst).apply(to: files, now: now).map(\.name) == ["c.dmg", "b.zip", "d.pdf", "a.mov"])
        #expect(LargeFileFilter(minimumBytes: 0, order: .name).apply(to: files, now: now).map(\.name) == ["a.mov", "b.zip", "c.dmg", "d.pdf"])
        #expect(LargeFileFilter(minimumBytes: 0, order: .largestFirst).apply(to: files, now: now).map(\.name) == ["a.mov", "b.zip", "d.pdf", "c.dmg"])
    }

    @Test("The lowest selectable minimum is the scan floor")
    func floor() {
        #expect(LargeFileFilter.selectableMinimums.first == LargeFileScanner(root: URL(filePath: "/")).floorBytes)
        #expect(LargeFileFilter.selectableMinimums.contains(LargeFileFilter.defaultMinimum))
    }
}
