import Foundation
import SystemTools

public struct DockTiles: Sendable {
    static let keptBackups = 10

    private let preferences: any DockPreferences
    private let backupFolder: URL
    private let runner: any ToolRunning

    public init(backupFolder: URL) {
        self.init(preferences: SystemDockPreferences(), backupFolder: backupFolder, runner: ToolRunner())
    }

    init(preferences: any DockPreferences, backupFolder: URL, runner: any ToolRunning) {
        self.preferences = preferences
        self.backupFolder = backupFolder
        self.runner = runner
    }

    @discardableResult
    @concurrent
    public func removeTiles(of app: URL) async throws -> Bool {
        guard let tiles = preferences.tiles() else { return false }
        let kept = Self.tiles(tiles, without: app)
        guard kept.count != tiles.count else { return false }
        try backUp(preferences.snapshot())
        guard preferences.setTiles(kept) else { return false }
        _ = try? await runner.run(ToolInvocation(URL(filePath: "/usr/bin/killall"), ["Dock"], timeout: .seconds(10)))
        return true
    }

    static func tiles(_ tiles: [[String: Any]], without app: URL) -> [[String: Any]] {
        let target = app.standardizedFileURL.plainPath.lowercased()
        return tiles.filter { tile in
            guard
                let data = tile["tile-data"] as? [String: Any],
                let file = data["file-data"] as? [String: Any],
                let string = file["_CFURLString"] as? String
            else { return true }
            let url = string.hasPrefix("file://") ? URL(string: string) : URL(filePath: string)
            return url.map { $0.standardizedFileURL.plainPath.lowercased() != target } ?? true
        }
    }

    private func backUp(_ snapshot: [String: Any]) throws {
        let manager = FileManager.default
        try manager.createDirectory(at: backupFolder, withIntermediateDirectories: true)
        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: true).timeSeparator(.omitted))
        let data = try PropertyListSerialization.data(fromPropertyList: snapshot, format: .xml, options: 0)
        try data.write(to: backupFolder.appending(path: "com.apple.dock-\(stamp).plist"), options: .withoutOverwriting)
        let backups = try manager.contentsOfDirectory(at: backupFolder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("com.apple.dock-") && $0.pathExtension == "plist" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in backups.dropFirst(Self.keptBackups) {
            try? manager.removeItem(at: old)
        }
    }
}
