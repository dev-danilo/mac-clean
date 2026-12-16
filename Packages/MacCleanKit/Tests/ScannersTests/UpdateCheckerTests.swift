import Foundation
import Synchronization
import SystemTools
import Testing
@testable import CleanCore
@testable import Scanners

@Suite("Update sources")
struct UpdateCheckerTests {
    let root = FileManager.default.temporaryDirectory.appending(path: "Updates-\(UUID().uuidString)", directoryHint: .isDirectory)

    private final class MemoryCache: CacheStoring {
        private let files = Mutex<[String: Data]>([:])

        func data(named name: String) -> Data? {
            files.withLock { $0[name] }
        }

        func store(_ data: Data, named name: String) {
            files.withLock { $0[name] = data }
        }
    }

    private struct Responses: UpdateFetching {
        let bodies: [String: String]

        func fetch(_ url: URL, etag: String?) async throws -> FetchedData {
            guard let body = bodies[url.absoluteString] else { throw URLError(.fileDoesNotExist) }
            return FetchedData(data: Data(body.utf8), etag: "1")
        }
    }

    private func app(_ name: String, version: String, info extra: [String: Any] = [:], files: [String: String] = [:]) throws -> InstalledApp {
        let url = root.appending(path: "\(name).app")
        try FileManager.default.createDirectory(at: url.appending(path: "Contents/Resources"), withIntermediateDirectories: true)
        var info: [String: Any] = ["CFBundleIdentifier": "com.example.\(name)", "CFBundleShortVersionString": version]
        info.merge(extra) { $1 }
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: url.appending(path: "Contents/Info.plist"))
        for (path, content) in files {
            let file = url.appending(path: path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(content.utf8).write(to: file)
        }
        return InstalledApp(url: url, bundleIdentifier: "com.example.\(name)", name: name, version: version)
    }

    @Test("Reads each source and keeps only newer versions")
    func sources() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let apps = [
            try app("sparkle", version: "1.0", info: ["SUFeedURL": "https://example.com/appcast.xml", "CFBundleVersion": "10"]),
            try app("store", version: "1.0", files: ["Contents/_MASReceipt/receipt": "r"]),
            try app("github", version: "1.0", files: ["Contents/Resources/app-update.yml": "provider: github\nowner: me\nrepo: tool\n"]),
            try app("generic", version: "1.0", files: ["Contents/Resources/app-update.yml": "provider: generic\nurl: 'https://example.com/dl'\n"]),
            try app("brewed", version: "1.0"),
            try app("current", version: "9.0")
        ]
        let fetcher = Responses(bodies: [
            "https://example.com/appcast.xml": """
            <rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"><channel>
            <item><sparkle:channel>beta</sparkle:channel><enclosure url="https://example.com/beta.zip" sparkle:version="30" sparkle:shortVersionString="3.0"/></item>
            <item><description><![CDATA[<ul><li>Faster &amp; safer</li></ul>]]></description>
            <enclosure url="https://example.com/sparkle.zip" sparkle:version="20" sparkle:shortVersionString="2.0"/>
            <sparkle:deltas><enclosure url="https://example.com/delta" sparkle:version="20"/></sparkle:deltas></item>
            </channel></rss>
            """,
            "https://itunes.apple.com/lookup?bundleId=com.example.store&entity=macSoftware&country=US":
                #"{"results":[{"version":"2.0","trackViewUrl":"https://apps.apple.com/app/id1"}]}"#,
            "https://api.github.com/repos/me/tool/releases/latest":
                #"{"tag_name":"v2.0","assets":[{"name":"Tool-x64.dmg","browser_download_url":"https://example.com/x64.dmg"},{"name":"Tool-arm64.dmg","browser_download_url":"https://example.com/arm64.dmg","digest":"sha256:ab"}]}"#,
            "https://example.com/dl/latest-mac.yml": "version: 2.0\nfiles:\n  - url: App-arm64.zip\n    sha512: abc=\n",
            "https://formulae.brew.sh/api/cask.json": """
            [{"version":"2.0,44","url":"https://example.com/brewed.dmg","sha256":"cd","artifacts":[{"app":["brewed.app"]}]},
             {"version":"9.0","url":"https://example.com/current.dmg","sha256":"ef","artifacts":[{"app":["current.app",{"target":"x"}]},{"zap":[]}]}]
            """
        ])
        let checker = UpdateChecker(
            cache: MemoryCache(), ownIdentifier: "local.macclean", fetcher: fetcher, country: "US"
        )

        let updates = await checker.updates(for: apps)

        #expect(updates.map(\.name) == ["brewed", "generic", "github", "sparkle", "store"])
        #expect(updates.first { $0.source == .sparkle }?.summary == "• Faster & safer")
        #expect(updates.map(\.newVersion) == ["2.0", "2.0", "2.0", "2.0", "2.0"])
        #expect(updates.map(\.source) == [.homebrew, .electron, .electron, .sparkle, .appStore])
        #expect(updates.map { $0.package?.url.lastPathComponent } == ["brewed.dmg", "App-arm64.zip", "arm64.dmg", "sparkle.zip", nil])
    }

    private struct LocalServer: UpdateDownloading, SignatureVerifying, FileRemoving, ToolRunning {
        let package: URL
        let trashFolder: URL

        func download(_ url: URL, to destination: URL) async throws {
            try FileManager.default.copyItem(at: package, to: destination)
        }

        func isSameSigner(_ candidate: URL, as installed: URL) -> Bool {
            true
        }

        func moveToTrash(_ url: URL) throws {
            _ = try trash(url)
        }

        func trash(_ url: URL) throws -> URL {
            try FileManager.default.createDirectory(at: trashFolder, withIntermediateDirectories: true)
            let destination = trashFolder.appending(path: url.lastPathComponent)
            try FileManager.default.moveItem(at: url, to: destination)
            return destination
        }

        func removePermanently(_ url: URL) throws {
            throw CocoaError(.featureUnsupported)
        }

        func run(_ invocation: ToolInvocation) async throws(ToolError) -> ToolOutput {
            if invocation.executable.lastPathComponent == "spctl" {
                return ToolOutput(status: 0, standardOutput: "", standardError: "")
            }
            return try await ToolRunner().run(invocation)
        }
    }

    @Test("A test app is updated from a local appcast")
    func appcastToInstall() async throws {
        let temporary = FileManager.default.temporaryDirectory.appending(path: "UpdateInstall-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
        let resolved = try #require(realpath(temporary.path(percentEncoded: false), nil))
        defer { free(resolved) }
        let base = URL(filePath: String(cString: resolved), directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: base) }
        defer { try? FileManager.default.removeItem(at: root) }
        let installed = try app("sample", version: "1.0", info: ["SUFeedURL": "https://example.com/appcast.xml"])
        let target = base.appending(path: "Applications/sample.app")
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: installed.url, to: target)
        _ = try app("sample", version: "2.0")
        let package = root.appending(path: "sample.zip")
        let packed = try await ToolRunner().run(ToolInvocation(
            URL(filePath: "/usr/bin/ditto"),
            ["-c", "-k", "--keepParent", installed.url.path(percentEncoded: false), package.path(percentEncoded: false)]
        ))
        try #require(packed.succeeded)
        let fetcher = Responses(bodies: ["https://example.com/appcast.xml": """
        <rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"><channel><item>
        <enclosure url="https://example.com/sample.zip" sparkle:version="2.0"/></item></channel></rss>
        """])
        let checker = UpdateChecker(cache: MemoryCache(), ownIdentifier: "local.macclean", fetcher: fetcher, country: "US")
        let found = await checker.updates(for: [InstalledApp(url: target, bundleIdentifier: "com.example.sample", name: "sample", version: "1.0")])
        let update = try #require(found.first)
        let server = LocalServer(package: package, trashFolder: base.appending(path: "Trash"))
        let policy = RemovalPolicy(
            pathGuard: PathGuard(environment: GuardEnvironment(
                homeDirectory: base.appending(path: "Users/me", directoryHint: .isDirectory),
                usersDirectory: base.appending(path: "Users", directoryHint: .isDirectory),
                appBundle: base.appending(path: "MacClean.app"), bundleIdentifier: "local.macclean", temporaryDirectories: [base]
            )),
            protectedItems: try ProtectedItemsStore(fileURL: base.appending(path: "protected.json"))
        )
        let installer = UpdateInstaller(policy: policy, downloader: server, verifier: server, runner: server, remover: server)

        try await installer.install(try #require(update.package), over: target, isOpen: { false })

        let info = try Data(contentsOf: target.appending(path: "Contents/Info.plist"))
        let values = try PropertyListSerialization.propertyList(from: info, format: nil) as? [String: Any]
        #expect(values?["CFBundleShortVersionString"] as? String == "2.0")
        #expect(FileManager.default.fileExists(atPath: base.appending(path: "Trash/sample.app").path(percentEncoded: false)))
    }

    @Test("A cask that Homebrew installed only points to the website")
    func brewManaged() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root.appending(path: "Caskroom/tool"), withIntermediateDirectories: true)
        let fetcher = Responses(bodies: ["https://formulae.brew.sh/api/cask.json": """
        [{"token":"tool","version":"2.0","url":"https://example.com/tool.dmg","sha256":"ab","homepage":"https://example.com",
          "artifacts":[{"app":["tool.app"]}]}]
        """])
        var source = HomebrewSource(cache: MemoryCache(), fetcher: fetcher)
        source.caskrooms = [root.appending(path: "Caskroom")]
        let release = await source.releases(forAppNames: ["tool.app"])["tool.app"]
        #expect(release?.package == nil)
        #expect(release?.page?.host() == "example.com")
    }

    @Test("Apple apps and MacClean itself are not checked")
    func excluded() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let checker = UpdateChecker(
            cache: MemoryCache(), ownIdentifier: "com.example.own", fetcher: Responses(bodies: [:]), country: "US"
        )
        let apps = [
            try app("own", version: "1.0"),
            InstalledApp(url: root.appending(path: "Safari.app"), bundleIdentifier: "com.apple.Safari", name: "Safari", version: "1")
        ]
        #expect(await checker.updates(for: apps).isEmpty)
    }

    @Test("Compares versions by number, not by text")
    func versions() {
        #expect(VersionNumber.isNewer("1.10", than: "1.9"))
        #expect(VersionNumber.isNewer("v2.0.1", than: "2.0"))
        #expect(!VersionNumber.isNewer("2.0", than: "2.0.0"))
        #expect(!VersionNumber.isNewer("latest", than: "1.0"))
    }
}
