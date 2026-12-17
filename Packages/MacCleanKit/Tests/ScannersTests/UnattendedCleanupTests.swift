import Foundation
import Testing
@testable import Scanners

@Suite("Unattended cleanup")
struct UnattendedCleanupTests {
    private let editor = RunningApp(bundleIdentifier: "com.example.editor", name: "Editor", bundleURL: nil)

    private func installed(_ sandbox: ScanSandbox) throws -> [InstalledApp] {
        try sandbox.app("Applications/Editor.app", identifier: "com.example.editor")
        try sandbox.app("Applications/Tool.app", identifier: "org.other.tool")
        return AppInventory(folders: [sandbox.url("Applications")]).scan()
    }

    private func names(
        _ sandbox: ScanSandbox,
        openAtScan: OpenApps = .none,
        openAtCleanup: OpenApps = .none
    ) async throws -> Set<String> {
        let scanner = SystemJunkScanner(
            locations: JunkLocations(home: sandbox.home),
            context: try sandbox.context(openApps: openAtScan, installedApps: try installed(sandbox))
        )
        return Set(await scanner.unattendedItems { openAtCleanup }.map(\.url.lastPathComponent))
    }

    private func caches() throws -> ScanSandbox {
        let sandbox = try ScanSandbox()
        try sandbox.file("Library/Caches/com.example.editor/data")
        try sandbox.file("Library/Caches/org.other.tool/data")
        try sandbox.file("Library/Caches/ms-playwright/browser")
        return sandbox
    }

    @Test("Takes only caches of installed apps")
    func installedOwner() async throws {
        #expect(try await names(try caches()) == ["com.example.editor", "org.other.tool"])
    }

    @Test("Leaves the cache of an app open at the scan or opened while measuring")
    func openApps() async throws {
        #expect(try await names(try caches(), openAtScan: OpenApps([editor]), openAtCleanup: OpenApps([editor])) == ["org.other.tool"])
        #expect(try await names(try caches(), openAtCleanup: OpenApps([editor])) == ["org.other.tool"])
    }

    @Test("Leaves logs, downloads and developer caches alone")
    func otherCategories() async throws {
        let sandbox = try ScanSandbox()
        try sandbox.file("Library/Logs/app.log")
        try sandbox.file("Downloads/movie.part")
        try sandbox.file(".npm/_cacache/entry")
        try sandbox.file("Library/Developer/Xcode/DerivedData/Project/data")

        #expect(try await names(sandbox).isEmpty)
    }
}
