import Foundation
import Testing
@testable import Scanners

@Suite("Trash")
struct TrashScannerTests {
    let sandbox: ScanSandbox

    init() throws {
        sandbox = try ScanSandbox()
    }

    @Test("Lists the first level with sizes, the biggest first, and skips .DS_Store")
    func listing() async throws {
        let trash = sandbox.home(".Trash")
        try sandbox.file(trash.appending(path: "small.txt"), size: 10_000)
        try sandbox.file(trash.appending(path: "Folder/a.bin"), size: 200_000)
        try sandbox.file(trash.appending(path: "Folder/b.bin"), size: 200_000)
        try sandbox.file(trash.appending(path: ".DS_Store"), size: 10)

        guard case .items(let items) = await TrashScanner(trash: trash).scan() else {
            Issue.record("Expected items")
            return
        }

        #expect(items.map(\.name) == ["Folder", "small.txt"])
        #expect(items[0].size >= 400_000)
        #expect(items.allSatisfy { $0.trashedAt != nil })
    }

    @Test("An empty or missing Trash is an empty list")
    func empty() async throws {
        guard case .items(let items) = await TrashScanner(trash: sandbox.home(".Trash")).scan() else {
            Issue.record("Expected items")
            return
        }
        #expect(items.isEmpty)
    }

    @Test("A Trash the app may not read asks for Full Disk Access instead of looking empty")
    func needsAccess() async throws {
        let trash = sandbox.home(".Trash")
        try sandbox.file(trash.appending(path: "x.txt"))
        chmod(trash.path(percentEncoded: false), 0o000)
        defer { chmod(trash.path(percentEncoded: false), 0o755) }

        guard case .needsFullDiskAccess = await TrashScanner(trash: trash).scan() else {
            Issue.record("Expected a permission state")
            return
        }
    }

    @Test("A Trash that fails to list is reported instead of looking empty")
    func unreadable() async throws {
        let trash = sandbox.home(".Trash")
        try sandbox.file(trash)

        guard case .unreadable = await TrashScanner(trash: trash).scan() else {
            Issue.record("Expected a failure")
            return
        }
    }

    @Test("Scanning does not change the Trash")
    func readsOnly() async throws {
        let trash = sandbox.home(".Trash")
        try sandbox.file(trash.appending(path: "x.txt"))
        _ = await TrashScanner(trash: trash).scan()
        #expect(sandbox.exists(trash.appending(path: "x.txt")))
    }
}
