import Foundation
import Testing
@testable import CleanCore

final class FakeDockPreferences: DockPreferences, @unchecked Sendable {
    private let lock = NSLock()
    private var storedTiles: [[String: Any]]?

    init(tiles: [[String: Any]]?) {
        storedTiles = tiles
    }

    func tiles() -> [[String: Any]]? {
        lock.withLock { storedTiles }
    }

    func setTiles(_ tiles: [[String: Any]]) -> Bool {
        lock.withLock { storedTiles = tiles }
        return true
    }

    func snapshot() -> [String: Any] {
        ["persistent-apps": tiles() ?? []]
    }
}

@Suite("Dock tiles")
struct DockTilesTests {
    let sandbox: Sandbox

    init() throws {
        sandbox = try Sandbox()
    }

    private static func tile(_ url: String) -> [String: Any] {
        ["tile-data": ["file-data": ["_CFURLString": url, "_CFURLStringType": 15]]]
    }

    @Test("Removes only the tiles that point to the app, whatever the letter case")
    func removesTiles() {
        let tiles = [
            Self.tile("file:///Applications/Foo.app/"),
            Self.tile("file:///Applications/Foo%20Pro.app/"),
            Self.tile("file:///APPLICATIONS/foo.app/"),
            ["tile-type": "spacer-tile"]
        ]

        let kept = DockTiles.tiles(tiles, without: URL(filePath: "/Applications/Foo.app"))

        #expect(kept.count == 2)
        #expect((kept.first?["tile-data"] as? [String: Any]).flatMap { ($0["file-data"] as? [String: Any])?["_CFURLString"] as? String }
            == "file:///Applications/Foo%20Pro.app/")
    }

    @Test("Backs up the Dock settings before changing them, restarts the Dock, and keeps the last 10 backups")
    func backsUpFirst() async throws {
        let backups = sandbox.url("Dock Backups")
        for index in 0..<12 {
            try sandbox.makeFile(backups.appending(path: "com.apple.dock-2020010\(index % 10)T00000\(index).000Z.plist"))
        }
        let preferences = FakeDockPreferences(tiles: [Self.tile("file:///Applications/Foo.app/"), Self.tile("file:///Applications/Bar.app/")])
        let runner = FakeToolRunner(responses: ["killall Dock": FakeToolRunner.succeeded()])

        let removed = try await DockTiles(preferences: preferences, backupFolder: backups, runner: runner)
            .removeTiles(of: URL(filePath: "/Applications/Foo.app"))

        #expect(removed)
        #expect(preferences.tiles()?.count == 1)
        #expect(runner.calls == ["killall Dock"])
        let files = try FileManager.default.contentsOfDirectory(atPath: backups.path(percentEncoded: false)).sorted()
        #expect(files.count == DockTiles.keptBackups)
        let newest = try #require(files.last)
        let data = try Data(contentsOf: backups.appending(path: newest))
        let saved = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        #expect((saved["persistent-apps"] as? [Any])?.count == 2)
    }

    @Test("Without a tile for the app, nothing is backed up or restarted")
    func nothingToRemove() async throws {
        let runner = FakeToolRunner()
        let removed = try await DockTiles(
            preferences: FakeDockPreferences(tiles: [Self.tile("file:///Applications/Bar.app/")]),
            backupFolder: sandbox.url("Dock Backups"),
            runner: runner
        ).removeTiles(of: URL(filePath: "/Applications/Foo.app"))
        #expect(!removed)
        #expect(runner.calls.isEmpty)
        #expect(!sandbox.exists(sandbox.url("Dock Backups")))
    }
}

@Suite("Uninstall steps")
struct UninstallStepsTests {
    private let app = RemovalRequest(url: URL(filePath: "/Applications/Foo.app"), allocatedSize: 1)
    private let user = RemovalRequest(url: URL(filePath: "/Users/me/Library/Caches/com.foo.Foo"), allocatedSize: 1)
    private let system = RemovalRequest(url: URL(filePath: "/Library/LaunchDaemons/com.foo.helper.plist"), allocatedSize: 1)

    @Test("The app goes first and alone, as a prerequisite; then the user's items; then /Library with one password")
    func order() {
        let steps = UninstallSteps.make(app: app, appNeedsFinder: false, userItems: [user], systemItems: [system], administratorPrompt: "p")
        #expect(steps.map(\.route) == [.trash, .trash, .trashAsAdministrator(prompt: "p")])
        #expect(steps.map(\.isPrerequisite) == [true, false, false])
        #expect(steps.map(\.requests) == [[app], [user], [system]])
    }

    @Test("Apps from the App Store or an installer go through the Finder")
    func finder() {
        let steps = UninstallSteps.make(app: app, appNeedsFinder: true, userItems: [], systemItems: [], administratorPrompt: "p")
        #expect(CleanupPlan(steps: steps, channel: .uninstaller).steps.map(\.route) == [.trashWithFinder])
    }
}
