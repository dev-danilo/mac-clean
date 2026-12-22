import Foundation

public struct JunkLocations: Sendable {
    struct VersionedTool: Sendable {
        let versions: URL
        let launcher: URL

        var bundles: URL { versions.appending(path: "bundles", directoryHint: .isDirectory) }
    }

    struct AIAppCaches: Sendable {
        let folder: URL
        let caches: [String]
        let bundleIdentifier: String
        let name: String
    }

    public let home: URL

    public init(home: URL) {
        self.home = home
    }

    var library: URL { home.appending(path: "Library", directoryHint: .isDirectory) }
    var caches: URL { library.appending(path: "Caches", directoryHint: .isDirectory) }
    var logs: URL { library.appending(path: "Logs", directoryHint: .isDirectory) }
    var xcode: URL { library.appending(path: "Developer/Xcode", directoryHint: .isDirectory) }
    var derivedData: URL { xcode.appending(path: "DerivedData", directoryHint: .isDirectory) }
    var coreSimulatorCaches: URL { library.appending(path: "Developer/CoreSimulator/Caches", directoryHint: .isDirectory) }
    var simulatorDevices: URL { library.appending(path: "Developer/CoreSimulator/Devices", directoryHint: .isDirectory) }
    var userCache: URL { home.appending(path: ".cache", directoryHint: .isDirectory) }
    var applicationSupport: URL { library.appending(path: "Application Support", directoryHint: .isDirectory) }
    var downloads: URL { home.appending(path: "Downloads", directoryHint: .isDirectory) }
    var iTunes: URL { library.appending(path: "iTunes", directoryHint: .isDirectory) }
    var deviceBackups: URL { applicationSupport.appending(path: "MobileSync/Backup", directoryHint: .isDirectory) }
    var claudeConfiguration: URL { home.appending(path: ".claude.json") }

    var mailDownloads: URL {
        library.appending(path: "Containers/com.apple.mail/Data/Library/Mail Downloads", directoryHint: .isDirectory)
    }

    var developerCaches: [URL] {
        [".npm/_cacache", ".npm/_npx", "Library/pnpm/store", ".bun/install/cache", ".gradle/caches", ".cargo/registry/cache"]
            .map { home.appending(path: $0, directoryHint: .isDirectory) }
    }

    var worktreeFolders: [URL] {
        [".cursor/worktrees", ".codex/worktrees"].map { home.appending(path: $0, directoryHint: .isDirectory) }
    }

    var versionedTools: [VersionedTool] {
        [("claude", "claude"), ("cursor-agent", "cursor-agent")].map { folder, launcher in
            VersionedTool(
                versions: home.appending(path: ".local/share/\(folder)/versions", directoryHint: .isDirectory),
                launcher: home.appending(path: ".local/bin/\(launcher)")
            )
        }
    }

    var aiAppCaches: [AIAppCaches] {
        let graphics = ["GPUCache", "DawnWebGPUCache", "DawnGraphiteCache"]
        return [
            AIAppCaches(
                folder: applicationSupport.appending(path: "Claude"), caches: ["Cache", "Code Cache"] + graphics,
                bundleIdentifier: "com.anthropic.claudefordesktop", name: "Claude"
            ),
            AIAppCaches(
                folder: applicationSupport.appending(path: "Cursor"), caches: ["CachedData", "CachedProfilesData", "Cache", "Code Cache"] + graphics,
                bundleIdentifier: "com.todesktop.230313mzl4w4u92", name: "Cursor"
            ),
            AIAppCaches(
                folder: applicationSupport.appending(path: "Code"), caches: ["CachedData", "CachedExtensionVSIXs", "CachedProfilesData", "Cache", "Code Cache"] + graphics,
                bundleIdentifier: "com.microsoft.VSCode", name: "Visual Studio Code"
            )
        ]
    }
}
