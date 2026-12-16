import Foundation
import Testing
@testable import FileWalker

@Suite("File walker")
struct FileWalkerTests {
    let tree: FixtureTree

    init() throws {
        tree = try FixtureTree.sample()
    }

    @Test("Counts every item and its allocated size like lstat does, root folder included")
    func matchesLstat() async throws {
        let summary = try await FileWalker().measure(tree.root)
        let expected = tree.expectedTotals()
        #expect(summary.items == expected.items)
        #expect(summary.allocatedBytes == expected.bytes)
        #expect(summary.inaccessibleDirectories == 0)
    }

    @Test("The root folder's own blocks count toward the total, as du counts them")
    func rootBlocksCount() {
        let root = RootItem(path: "/Volumes/Old", isDirectory: true, device: 7, allocatedSize: 4_096)
        #expect(Traversal<Void>(options: WalkOptions(), root: root).summary.allocatedBytes == 4_096)
    }

    @Test("Counts a file with several hard links once")
    func hardLinksCountOnce() async throws {
        try tree.hardLink("docs/report-link.pdf", to: "docs/report.pdf")
        try tree.hardLink("cache/report-copy.pdf", to: "docs/report.pdf")
        let summary = try await FileWalker().measure(tree.root)
        #expect(summary.duplicateHardLinks == 2)
        #expect(summary.allocatedBytes == tree.expectedTotals().bytes)
    }

    @Test("Finds a file with several hard links once, even when it is empty")
    func hardLinksFoundOnce() async throws {
        try tree.file("zero/empty.txt", size: 0)
        try tree.hardLink("zero/empty-link.txt", to: "zero/empty.txt")
        try tree.hardLink("docs/report-link.pdf", to: "docs/report.pdf")
        let search = try await FileWalker().files(under: tree.root) { $0.kind == .file }
        let names = search.files.map(\.url.lastPathComponent)
        #expect(names.count { $0.hasPrefix("empty") } == 1)
        #expect(names.count { $0.hasPrefix("report") } == 1)
    }

    @Test("Never follows symbolic links")
    func symlinksAreNotFollowed() async throws {
        let search = try await FileWalker().files(under: tree.root) { _ in true }
        let paths = search.files.map { $0.url.path(percentEncoded: false) }
        #expect(paths.contains { $0.contains("link-to-docs/") } == false)
        let link = try #require(search.files.first { $0.url.lastPathComponent == "link-to-docs" })
        #expect(link.attributes.kind == .symbolicLink)
        #expect(search.files.contains { $0.url.lastPathComponent == "loop" && $0.attributes.kind == .symbolicLink })
    }

    @Test("Keeps going past a folder it cannot read and counts it")
    func inaccessibleFolder() async throws {
        let locked = try tree.directory("locked")
        try tree.file("locked/secret.txt", size: 100)
        chmod(locked.path(percentEncoded: false), 0)
        let summary = try await FileWalker().measure(tree.root)
        #expect(summary.inaccessibleDirectories == 1)
        #expect(summary.items == tree.expectedTotals().items)
    }

    @Test("Stops partway through when cancelled")
    func cancellation() async throws {
        for index in 0..<300 {
            try tree.file("many/\(index)/file.txt", size: 1)
        }
        let recorder = ProgressRecorder()
        let walker = FileWalker(options: WalkOptions(maxConcurrency: 1))
        let root = tree.root
        await #expect(throws: CancellationError.self) {
            try await walker.measure(root) { progress in
                recorder.record(progress)
                withUnsafeCurrentTask { $0?.cancel() }
            }
        }
        let events = recorder.recorded
        #expect(events.isEmpty == false)
        #expect(events.contains(where: \.isFinal) == false)
        #expect(events.allSatisfy { $0.directories < 300 })
    }

    @Test("Keeps names with accents, emoji and spaces intact")
    func unusualNames() async throws {
        let names = ["Relatório de ação.txt", "🚀 launch notes", "e\u{301}cole", "  spaced  "]
        for name in names {
            try tree.file("names/\(name)", size: 1)
        }
        let search = try await FileWalker().files(under: tree.url("names")) { _ in true }
        #expect(Set(search.files.map(\.url.lastPathComponent)) == Set(names))
    }

    @Test("Lists a folder with more items than fit in one buffer")
    func largeFolder() async throws {
        for index in 0..<3_000 {
            try tree.file("big/a-fairly-long-file-name-to-fill-the-buffer-\(index).dat", size: 0)
        }
        let summary = try await FileWalker().measure(tree.url("big"))
        #expect(summary.items == 3_000)
    }

    @Test("Returns only the files that pass the filter, with path, size and dates")
    func fileSearch() async throws {
        let search = try await FileWalker().files(under: tree.root) { attributes in
            attributes.kind == .file && attributes.allocatedSize >= 100_000
        }
        let found = search.files.sorted { $0.url.lastPathComponent < $1.url.lastPathComponent }
        #expect(found.map(\.url.lastPathComponent) == ["Tool", "blob.bin", "report.pdf"])
        let report = try #require(found.last)
        #expect(report.url == tree.url("docs/report.pdf"))
        #expect(report.isPackage == false)
        #expect(report.attributes.allocatedSize == tree.allocatedSize("docs/report.pdf"))
        #expect(report.attributes.logicalSize == 200_000)
        #expect(abs(report.attributes.modified.timeIntervalSinceNow) < 120)
    }

    @Test("A package is found as one item with the size of everything inside")
    func searchTreatsPackagesAsItems() async throws {
        let walker = FileWalker(options: WalkOptions(packageExtensions: ["APP"]))
        let search = try await walker.files(under: tree.root) { $0.allocatedSize >= 100_000 }
        let package = try #require(search.files.first { $0.isPackage })
        #expect(package.url.lastPathComponent == "Tool.app")
        #expect(package.attributes.allocatedSize == tree.expectedTotals(under: "Tool.app").bytes)
        #expect(search.files.contains { $0.url.path(percentEncoded: false).contains("Tool.app/Contents") } == false)
        #expect(search.summary.allocatedBytes == tree.expectedTotals().bytes)
    }

    @Test("The search scope leaves out hidden items and the folders it names")
    func searchScope() async throws {
        try tree.file(".secret/config", size: 10)
        try tree.file(".hidden-file", size: 10)
        try tree.file("project/node_modules/lib/index.js", size: 10)
        try tree.file("project/src/main.js", size: 10)
        try tree.file("skipped/inside.txt", size: 10)
        let scope = SearchScope(skipsHiddenItems: true, skippedFolderNames: ["node_modules"], skippedFolders: [tree.url("skipped")])
        let search = try await FileWalker().files(under: tree.root, scope: scope) { $0.kind == .file }
        let names = Set(search.files.map(\.url.lastPathComponent))
        #expect(names.contains("main.js"))
        #expect(names.isDisjoint(with: ["config", ".hidden-file", "index.js", "inside.txt"]))
    }

    @Test("Measures a single file root")
    func fileRoot() async throws {
        let summary = try await FileWalker().measure(tree.url("cache/blob.bin"))
        #expect(summary.items == 1)
        #expect(summary.allocatedBytes == tree.allocatedSize("cache/blob.bin"))
    }

    @Test("Refuses a root that does not exist or is not a folder where one is needed")
    func badRoots() async {
        await #expect(throws: WalkError.self) {
            try await FileWalker().measure(tree.url("missing"))
        }
        await #expect(throws: WalkError.notADirectory(path: tree.url("a.txt").path(percentEncoded: false))) {
            try await FileWalker().spaceTree(of: tree.url("a.txt"))
        }
    }

    @Test("Options keep a usable concurrency and lowercase package extensions")
    func optionsAreNormalized() {
        let options = WalkOptions(packageExtensions: ["App"], maxConcurrency: 0)
        #expect(options.maxConcurrency == 1)
        #expect(options.packageExtensions == ["app"])
    }

    @Test("Sends progress at most ten times a second and once more at the end")
    func progressIsThrottled() async throws {
        for index in 0..<400 {
            try tree.file("progress/\(index)/f", size: 1)
        }
        let recorder = ProgressRecorder()
        let clock = ContinuousClock()
        let start = clock.now
        _ = try await FileWalker().measure(tree.root) { recorder.record($0) }
        let elapsed = clock.now - start
        let events = recorder.recorded
        #expect(events.last?.isFinal == true)
        #expect(events.count(where: \.isFinal) == 1)
        #expect(events.count <= Int(elapsed / ProgressThrottle().interval) + 2)
    }

    @Test("The throttle lets one event through per interval")
    func throttle() {
        var throttle = ProgressThrottle()
        let start = ContinuousClock.now
        let decisions = [0, 50, 100, 199, 200].map { throttle.shouldEmit(at: start + .milliseconds($0)) }
        #expect(decisions == [true, false, true, false, true])
    }
}
