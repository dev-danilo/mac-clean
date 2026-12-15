import Foundation
import Testing
@testable import Scanners

@Suite("App leftovers")
struct LeftoverTests {
    static let team = "ABCDE12345"

    let sandbox: ScanSandbox
    let foo: InstalledApp
    let fooPro: InstalledApp
    let fooPlus: InstalledApp

    init() throws {
        sandbox = try ScanSandbox()
        foo = InstalledApp(
            url: try sandbox.app("Applications/Foo.app", identifier: "com.foo.Foo", name: "Foo"),
            bundleIdentifier: "com.foo.Foo", name: "Foo", version: "1", teamIdentifier: Self.team, privilegedHelpers: ["com.foo.helpertool"]
        )
        fooPro = InstalledApp(
            url: try sandbox.app("Applications/Foo Pro.app", identifier: "com.foo.Foo.Pro", name: "Foo Pro"),
            bundleIdentifier: "com.foo.Foo.Pro", name: "Foo Pro", version: "1", teamIdentifier: Self.team
        )
        fooPlus = InstalledApp(
            url: try sandbox.app("Applications/FooPlus.app", identifier: "com.foo.FooPlus", name: "FooPlus"),
            bundleIdentifier: "com.foo.FooPlus", name: "FooPlus", version: "1"
        )
    }

    private func scanner(known: Set<String> = [], signedByTeam: Set<String> = []) throws -> LeftoverScanner {
        let policy = try sandbox.policy()
        return LeftoverScanner(
            home: sandbox.home,
            systemLibrary: sandbox.url("Library"),
            ownIdentifier: "local.macclean",
            isVisible: { policy.screen($0) == nil },
            isKnownApp: { identifier in known.contains { $0.lowercased() == identifier } },
            signatures: SignatureReader { url in
                signedByTeam.contains(url.lastPathComponent) ? CodeSignature.Details(team: Self.team, entitlements: [:]) : nil
            }
        )
    }

    private func names(_ footprint: AppFootprint?) -> Set<String> {
        Set(footprint?.leftovers.map(\.url.lastPathComponent) ?? [])
    }

    private func launchPlist(_ url: URL, program: String) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["Label": url.deletingPathExtension().lastPathComponent, "Program": program], format: .xml, options: 0)
            .write(to: url)
    }

    @Test("Finds what an app spread in each folder, by bundle ID, by name where apps use names, and in /Library when signed by its team")
    func footprint() async throws {
        for path in [
            "Library/Preferences/com.foo.Foo.plist", "Library/Preferences/ByHost/com.foo.Foo.0123456789AB.plist",
            "Library/Caches/com.foo.Foo/data", "Library/Application Support/Foo/db", "Library/Logs/Foo/foo.log",
            "Library/Containers/com.foo.Foo/Data/x", "Library/Saved Application State/com.foo.Foo.savedState/window.data",
            "Library/HTTPStorages/com.foo.Foo/storage", "Library/WebKit/com.foo.Foo/x", "Library/Cookies/com.foo.Foo.binarycookies",
            "Library/Application Scripts/com.foo.Foo/script", "Library/Preferences/com.bar.Bar.plist"
        ] {
            try sandbox.file(path)
        }
        try launchPlist(sandbox.home("Library/LaunchAgents/com.foo.updater.plist"), program: foo.url.appending(path: "Contents/MacOS/updater").path(percentEncoded: false))
        let helper = try sandbox.file(sandbox.url("Library/PrivilegedHelperTools/com.foo.helpertool"))
        try launchPlist(sandbox.url("Library/LaunchDaemons/com.foo.helpertool.plist"), program: helper.path(percentEncoded: false))
        try sandbox.app("Users/me/Library/Input Methods/FooInput.app", identifier: "com.foo.Foo.input")

        let footprints = try await scanner(signedByTeam: ["com.foo.helpertool"]).footprints(of: [foo, fooPro, fooPlus])
        let result = try #require(footprints.first { $0.app == foo })

        #expect(names(result) == [
            "com.foo.Foo.plist", "com.foo.Foo.0123456789AB.plist", "com.foo.Foo", "Foo", "com.foo.Foo.savedState",
            "com.foo.Foo.binarycookies", "com.foo.updater.plist", "FooInput.app", "com.foo.helpertool.plist", "com.foo.helpertool"
        ])
        #expect(result.leftovers.filter(\.location.needsAdministrator).map(\.url.lastPathComponent).sorted()
            == ["com.foo.helpertool", "com.foo.helpertool.plist"])
        #expect(result.leftovers.filter { $0.isCheckedByDefault == false }.map(\.url.lastPathComponent).sorted() == ["Foo", "Foo"])
        #expect(result.appSize > 0)
        #expect(result.totalSize > result.appSize)
    }

    @Test("Items in /Library need the app's team on both sides; a fake app can't claim another developer's helpers")
    func systemItemsNeedTheTeam() async throws {
        let fake = InstalledApp(
            url: try sandbox.app("Users/me/Applications/Fake.app", identifier: "at.obdev", name: "Fake"),
            bundleIdentifier: "at.obdev", name: "Fake", version: "1", teamIdentifier: "EVILTEAM01",
            privilegedHelpers: ["at.obdev.littlesnitchd"]
        )
        let daemon = try sandbox.file(sandbox.url("Library/PrivilegedHelperTools/at.obdev.littlesnitchd"))
        try launchPlist(sandbox.url("Library/LaunchDaemons/at.obdev.littlesnitchd.plist"), program: daemon.path(percentEncoded: false))
        try sandbox.file(sandbox.url("Library/PrivilegedHelperTools/com.foo.helpertool"))

        let footprints = try await scanner(signedByTeam: ["at.obdev.littlesnitchd"]).footprints(of: [fake, foo])

        #expect(names(footprints.first { $0.app == fake }).isEmpty)
        #expect(names(footprints.first { $0.app == foo }).isEmpty)
    }

    @Test("An app that claims an Apple identifier takes nothing and is not listed")
    func appleIdentifierCannotClaim() async throws {
        let impostor = InstalledApp(
            url: try sandbox.app("Users/me/Applications/Impostor.app", identifier: "com.apple", name: "Impostor"),
            bundleIdentifier: "com.apple", name: "Impostor", version: "1"
        )
        try sandbox.file("Library/Preferences/com.apple.dock.plist")
        try sandbox.file("Library/Saved Application State/com.apple.finder.savedState/w")

        let footprints = try await scanner().footprints(of: [impostor, foo])

        #expect(footprints.map(\.app) == [foo])
        #expect(names(footprints.first).isEmpty)
    }

    @Test("Foo and Foo Pro don't take each other's files; with Foo Pro gone, its files come unchecked under Foo")
    func similarNames() async throws {
        for path in [
            "Library/Preferences/com.foo.Foo.plist", "Library/Preferences/com.foo.Foo.Pro.plist", "Library/Preferences/com.foo.FooPlus.plist",
            "Library/Caches/Foo/a", "Library/Caches/Foo Pro/a", "Library/Application Support/FooPlus/a"
        ] {
            try sandbox.file(path)
        }

        let all = try await scanner().footprints(of: [foo, fooPro, fooPlus])
        #expect(names(all.first { $0.app == foo }) == ["com.foo.Foo.plist", "Foo"])
        #expect(names(all.first { $0.app == fooPro }) == ["com.foo.Foo.Pro.plist", "Foo Pro"])
        #expect(names(all.first { $0.app == fooPlus }) == ["com.foo.FooPlus.plist", "FooPlus"])

        let withoutPro = try await scanner().footprints(of: [foo, fooPlus])
        let leftovers = try #require(withoutPro.first { $0.app == foo }).leftovers
        #expect(leftovers.first { $0.url.lastPathComponent == "com.foo.Foo.Pro.plist" }?.isCheckedByDefault == false)
        #expect(leftovers.first { $0.url.lastPathComponent == "com.foo.Foo.plist" }?.isCheckedByDefault == true)
    }

    @Test("Group containers of the same developer show up as shared and unchecked")
    func groupContainers() async throws {
        try sandbox.file("Library/Group Containers/group.com.foo.Foo/data")
        try sandbox.file("Library/Group Containers/\(Self.team).com.foo.shared/data")
        try sandbox.file("Library/Group Containers/ZZZZZ99999.com.other/data")

        let footprints = try await scanner().footprints(of: [foo, fooPro])
        let fooItems = try #require(footprints.first { $0.app == foo }).leftovers
        let proItems = try #require(footprints.first { $0.app == fooPro }).leftovers

        #expect(Set(fooItems.map(\.url.lastPathComponent)) == ["group.com.foo.Foo", "\(Self.team).com.foo.shared"])
        #expect(fooItems.allSatisfy { $0.isShared && $0.isCheckedByDefault == false })
        #expect(proItems.map(\.url.lastPathComponent) == ["\(Self.team).com.foo.shared"])
    }

    @Test("Leftovers of apps that are gone are grouped by app; installed, known, Apple and own items stay out")
    func orphans() async throws {
        for path in [
            "Library/Preferences/com.gone.App.plist", "Library/Caches/com.gone.App/a", "Library/Caches/com.gone.App.helper/a",
            "Library/Containers/com.gone.App/Data/a", "Library/Saved Application State/com.gone.App.savedState/w",
            "Library/Group Containers/group.com.gone.App/a", "Library/Containers/group.com.apple.notes/a",
            "Library/Group Containers/243LU875E5.groups.com.apple.podcasts/a", "Library/Group Containers/\(Self.team).com.foo.shared/a",
            "Library/Preferences/com.foo.Foo.plist", "Library/Preferences/com.apple.Finder.plist", "Library/Preferences/local.macclean.plist",
            "Library/Preferences/com.known.App.plist", "Library/Caches/com.known.App.helper/a", "Library/Application Support/Google/a",
            "Library/Preferences/com.short.plist", "Library/Preferences/com.other.Tool.plist"
        ] {
            try sandbox.file(path)
        }

        let groups = try await scanner(known: ["com.known.App"]).orphans(installed: [foo])

        #expect(groups.map(\.bundleIdentifier).sorted() == ["com.gone.App", "com.other.Tool"])
        let gone = try #require(groups.first { $0.bundleIdentifier == "com.gone.App" })
        #expect(gone.leftovers.count == 6)
        #expect(gone.name == "Gone App")
        #expect(gone.leftovers.allSatisfy { $0.isCheckedByDefault == false })
    }

    @Test("Two copies of the same bundle ID share the data, so it comes unchecked for both")
    func duplicateIdentifiersShareData() async throws {
        let copy = InstalledApp(
            url: try sandbox.app("Users/me/Applications/Foo.app", identifier: "com.foo.Foo", name: "Foo"),
            bundleIdentifier: "com.foo.Foo", name: "Foo", version: "1", teamIdentifier: Self.team
        )
        try sandbox.file("Library/Preferences/com.foo.Foo.plist")
        let footprints = try await scanner().footprints(of: [foo, copy])
        for footprint in footprints {
            let preferences = try #require(footprint.leftovers.first { $0.url.lastPathComponent == "com.foo.Foo.plist" })
            #expect(preferences.isShared)
            #expect(preferences.isCheckedByDefault == false)
        }
    }

    @Test("Scanning leftovers only reads")
    func onlyReads() async throws {
        try sandbox.file("Library/Preferences/com.gone.App.plist")
        try sandbox.file("Library/Caches/com.foo.Foo/a")
        let before = try snapshot()
        _ = try await scanner().footprints(of: [foo])
        _ = try await scanner().orphans(installed: [foo])
        #expect(try snapshot() == before)
    }

    private func snapshot() throws -> [String: Date] {
        var result: [String: Date] = [:]
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        let enumerator = FileManager.default.enumerator(at: sandbox.root, includingPropertiesForKeys: keys)
        while let url = enumerator?.nextObject() as? URL {
            result[url.path(percentEncoded: false)] = try url.resourceValues(forKeys: Set(keys)).contentModificationDate
        }
        return result
    }
}
