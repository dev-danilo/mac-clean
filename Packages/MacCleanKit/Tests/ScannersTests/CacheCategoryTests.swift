@testable import CleanCore
import Foundation
import Testing
@testable import Scanners

@Suite("System Junk: caches and logs")
struct CacheCategoryTests {
    let sandbox: ScanSandbox

    init() throws {
        sandbox = try ScanSandbox()
    }

    @Test("Each folder in Caches is an item, checked, with its size; guarded and protected ones are hidden")
    func appCaches() async throws {
        try sandbox.file("Library/Caches/com.example.editor/index.db", size: 50_000)
        try sandbox.file("Library/Caches/com.example.browser/cache.db", size: 20_000)
        try sandbox.file("Library/Caches/com.apple.bird/session.db", size: 20_000)
        try sandbox.file("Library/Caches/com.example.kept/data.db", size: 20_000)
        try sandbox.file("Library/Caches/local.macclean/own.db", size: 20_000)
        let policy = try sandbox.policy()
        try policy.protectedItems.protect(sandbox.home("Library/Caches/com.example.kept"))

        let result = await sandbox.scan(.appCaches, in: try sandbox.context(policy: policy))

        #expect(result.names == ["com.example.editor", "com.example.browser"])
        #expect(result.items.allSatisfy { $0.isChecked })
        #expect(result.items.first?.url.lastPathComponent == "com.example.editor")
        #expect((result.item(named: "com.example.editor")?.size ?? 0) >= 50_000)
    }

    @Test("The cache of an open app, or of its vendor, shows up unchecked, with the reason")
    func openAppCache() async throws {
        try sandbox.file("Library/Caches/com.example.editor/index.db")
        try sandbox.file("Library/Caches/com.example.editor.helper/index.db")
        try sandbox.file("Library/Caches/Browser/cache.db")
        try sandbox.file("Library/Caches/com.example.other/cache.db")
        try sandbox.file("Library/Caches/BraveSoftware/Brave-Browser/cache.db")
        try sandbox.file("Library/Caches/AppleSpell/cache.db")
        let openApps = OpenApps([
            RunningApp(bundleIdentifier: "com.example.editor", name: "Editor", bundleURL: nil),
            RunningApp(bundleIdentifier: "com.example.browser", name: "Browser", bundleURL: nil),
            RunningApp(bundleIdentifier: "com.brave.Browser", name: "Brave Browser", bundleURL: nil),
            RunningApp(bundleIdentifier: "com.apple.Safari", name: "Safari", bundleURL: nil)
        ])

        let result = await sandbox.scan(.appCaches, in: try sandbox.context(openApps: openApps))

        #expect(result.item(named: "com.example.editor")?.isChecked == false)
        #expect(result.item(named: "com.example.editor")?.detail == .ownerIsOpen("Editor"))
        #expect(result.item(named: "com.example.editor.helper")?.isChecked == false)
        #expect(result.item(named: "Browser")?.isChecked == false)
        #expect(result.item(named: "com.example.other")?.isChecked == true)
        #expect(result.item(named: "BraveSoftware")?.detail == .ownerIsOpen("Brave Browser"))
        #expect(result.item(named: "AppleSpell")?.isChecked == true)
    }

    @Test("Logs, Xcode and developer caches are checked; DerivedData is unchecked while Xcode is open")
    func developerFolders() async throws {
        try sandbox.file("Library/Logs/Editor/editor.log")
        try sandbox.file("Library/Developer/Xcode/DerivedData/App-abc/Build/x.o")
        try sandbox.file("Library/Developer/Xcode/iOS DeviceSupport/18.0 (22A)/Symbols/lib.dylib")
        try sandbox.file("Library/Developer/Xcode/watchOS DeviceSupport/11.0/Symbols/lib.dylib")
        try sandbox.file("Library/Developer/Xcode/Archives/2026-12-01/App.xcarchive/Info.plist")
        try sandbox.file("Library/Developer/CoreSimulator/Caches/dyld/cache.bin")
        for path in [".npm/_cacache/index", ".npm/_npx/abc/pkg", "Library/pnpm/store/v3/x", ".bun/install/cache/x", ".gradle/caches/x", ".cargo/registry/cache/x"] {
            try sandbox.file(path)
        }
        try sandbox.file(".npm/_logs/debug.log")

        let logs = await sandbox.scan(.logs, in: try sandbox.context())
        #expect(logs.names == ["Editor"])
        #expect(logs.items.allSatisfy { $0.isChecked })

        let xcode = await sandbox.scan(.xcode, in: try sandbox.context())
        #expect(xcode.names == ["App-abc", "18.0 (22A)", "11.0", "dyld"])
        #expect(xcode.items.allSatisfy { $0.isChecked })

        let xcodeOpen = OpenApps([RunningApp(bundleIdentifier: "com.apple.dt.Xcode", name: "Xcode", bundleURL: nil)])
        let whileOpen = await sandbox.scan(.xcode, in: try sandbox.context(openApps: xcodeOpen))
        #expect(whileOpen.item(named: "App-abc")?.isChecked == false)
        #expect(whileOpen.item(named: "App-abc")?.detail == .ownerIsOpen("Xcode"))
        #expect(whileOpen.item(named: "dyld")?.isChecked == true)

        let developer = await sandbox.scan(.developerCaches, in: try sandbox.context())
        #expect(developer.names == ["_cacache", "_npx", "store", "cache", "caches"])
        #expect(developer.items.count == 6)
        #expect(developer.items.allSatisfy { $0.isChecked })
    }

    @Test("~/.cache comes unchecked and without the Hugging Face folder")
    func userCache() async throws {
        try sandbox.file(".cache/pip/http/a")
        try sandbox.file(".cache/huggingface/hub/model.bin")
        try sandbox.file(".cache/HuggingFace-old/x")

        let result = await sandbox.scan(.userCache, in: try sandbox.context())

        #expect(result.names == ["pip", "HuggingFace-old"])
        #expect(result.items.allSatisfy { !$0.isChecked })
    }

    @Test("AI tool caches are checked, and unchecked while their app is open")
    func aiCaches() async throws {
        for path in [
            "Library/Application Support/Claude/Cache/a", "Library/Application Support/Claude/Code Cache/a",
            "Library/Application Support/Claude/claude_desktop_config.json",
            "Library/Application Support/Cursor/CachedData/a", "Library/Application Support/Cursor/User/settings.json",
            "Library/Application Support/Code/CachedData/a", "Library/Application Support/Code/CachedExtensionVSIXs/a",
            "Library/Application Support/Code/Cache/a", "Library/Application Support/Code/User/settings.json"
        ] {
            try sandbox.file(path)
        }

        let result = await sandbox.scan(.aiTools, in: try sandbox.context())
        #expect(result.items.count == 6)
        #expect(result.items.allSatisfy { $0.isChecked })
        #expect(!result.names.contains("User"))

        let claudeOpen = OpenApps([RunningApp(bundleIdentifier: "com.anthropic.claudefordesktop", name: "Claude", bundleURL: nil)])
        let whileOpen = await sandbox.scan(.aiTools, in: try sandbox.context(openApps: claudeOpen))
        let claude = whileOpen.items.filter { $0.url.path(percentEncoded: false).contains("/Claude/") }
        #expect(claude.count == 2)
        #expect(claude.allSatisfy { !$0.isChecked && $0.detail == .ownerIsOpen("Claude") })
        #expect(whileOpen.items.filter { $0.isChecked }.count == 4)
    }

    @Test("Electron caches of AI apps follow their app, and the folders with data are never offered", arguments: [
        ("Claude", "com.anthropic.claudefordesktop", ["GPUCache", "DawnWebGPUCache", "DawnGraphiteCache"]),
        ("Cursor", "com.todesktop.230313mzl4w4u92", ["Cache", "Code Cache", "GPUCache", "CachedProfilesData", "DawnWebGPUCache", "DawnGraphiteCache"]),
        ("Code", "com.microsoft.VSCode", ["Code Cache", "GPUCache", "CachedProfilesData", "DawnWebGPUCache", "DawnGraphiteCache"])
    ])
    func electronCaches(folder: String, bundleIdentifier: String, caches: [String]) async throws {
        for name in caches + ["User", "WebStorage", "agent-host", "agentSessionData"] {
            try sandbox.file("Library/Application Support/\(folder)/\(name)/a")
        }

        let closed = await sandbox.scan(.aiTools, in: try sandbox.context())
        #expect(closed.names.sorted() == caches.sorted())
        #expect(closed.items.allSatisfy { $0.isChecked })

        let open = OpenApps([RunningApp(bundleIdentifier: bundleIdentifier, name: folder, bundleURL: nil)])
        let whileOpen = await sandbox.scan(.aiTools, in: try sandbox.context(openApps: open))
        #expect(whileOpen.names.sorted() == caches.sorted())
        #expect(whileOpen.items.allSatisfy { !$0.isChecked && $0.detail == .ownerIsOpen(folder) })
    }

    @Test("Old CLI versions are checked, the current one is kept and one that is running comes unchecked")
    func oldVersions() async throws {
        let current = try sandbox.file(".local/share/claude/versions/2.1.346", size: 40_000)
        try sandbox.file(".local/share/claude/versions/2.1.336", size: 40_000)
        let running = try sandbox.file(".local/share/claude/versions/2.1.337", size: 40_000)
        try sandbox.symlink(".local/bin/claude", to: current)
        try sandbox.file(".local/share/cursor-agent/versions/1.0/agent")

        let processes = ProcessSnapshot(entries: [ProcessSnapshot.Entry(executable: running.path(percentEncoded: false), workingDirectory: nil)])
        let result = await sandbox.scan(.oldAIVersions, in: try sandbox.context(processes: processes))

        #expect(result.names == ["2.1.336", "2.1.337"])
        #expect(result.item(named: "2.1.336")?.isChecked == true)
        #expect(result.item(named: "2.1.337")?.isChecked == false)
        #expect(result.item(named: "2.1.337")?.detail == .versionInUse)
    }

    @Test("Versions kept in bundles are found through their links, without the current one or the updater's markers")
    func bundledVersions() async throws {
        let versions = ".local/share/claude/versions"
        try sandbox.file("\(versions)/2.1.300")
        let running = try sandbox.file("\(versions)/bundles/2.1.353@bb/claude.app/Contents/MacOS/claude")
        for bundle in ["2.1.352@aa", "2.1.355@cc", "2.1.355@dd", ".unlinked-2.1.355@cc"] {
            try sandbox.file("\(versions)/bundles/\(bundle)/claude.app/Contents/MacOS/claude")
        }
        let folder = sandbox.home.appending(path: versions)
        for (version, bundle) in [("2.1.352", "2.1.352@aa"), ("2.1.353", "2.1.353@bb"), ("2.1.355", "2.1.355@dd")] {
            try FileManager.default.createSymbolicLink(
                atPath: folder.appending(path: version).path(percentEncoded: false),
                withDestinationPath: "bundles/\(bundle)/claude.app/Contents/MacOS/claude"
            )
        }
        let launchers = sandbox.home.appending(path: ".local/bin")
        try FileManager.default.createDirectory(at: launchers, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(
            at: launchers.appending(path: "claude"), withDestinationURL: folder.appending(path: "2.1.355")
        )

        let processes = ProcessSnapshot(entries: [ProcessSnapshot.Entry(executable: running.path(percentEncoded: false), workingDirectory: nil)])
        let result = await sandbox.scan(.oldAIVersions, in: try sandbox.context(processes: processes))

        #expect(result.names == ["2.1.300", "2.1.352@aa", "2.1.353@bb", "2.1.355@cc"])
        #expect(result.item(named: "2.1.352@aa")?.isChecked == true)
        #expect(result.item(named: "2.1.353@bb")?.isChecked == false)
        #expect(result.item(named: "2.1.353@bb")?.detail == .versionInUse)
    }

    @Test("Items that can't be read completely are hidden, because the guard would refuse them")
    func unreadableItems() async throws {
        try sandbox.file("Library/Caches/com.example.open/a")
        let locked = try sandbox.file("Library/Caches/com.example.locked/inner/a")
        chmod(locked.deletingLastPathComponent().path(percentEncoded: false), 0)

        let result = await sandbox.scan(.appCaches, in: try sandbox.context())

        #expect(result.names == ["com.example.open"])
    }
}
