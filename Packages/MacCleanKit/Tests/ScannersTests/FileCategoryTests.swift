import Foundation
import Testing
@testable import Scanners

@Suite("System Junk: downloads, devices and projects")
struct FileCategoryTests {
    let sandbox: ScanSandbox

    init() throws {
        sandbox = try ScanSandbox()
    }

    @Test("Incomplete downloads only in the first level of Downloads; a recent one comes unchecked")
    func incompleteDownloads() async throws {
        let old = Date.now.addingTimeInterval(-3_600)
        for name in ["movie.crdownload", "big.part", "file.partial", "x.opdownload", "Archive.zip"] {
            try sandbox.file("Downloads/\(name)", modified: old)
        }
        try sandbox.file("Downloads/Safari.download/data.bin")
        try sandbox.setModified(sandbox.home("Downloads/Safari.download"), old)
        try sandbox.file("Downloads/nested/deep.crdownload", modified: old)
        try sandbox.file("Downloads/now.crdownload")

        let result = await sandbox.scan(.incompleteDownloads, in: try sandbox.context())

        #expect(result.names == ["movie.crdownload", "big.part", "file.partial", "x.opdownload", "Safari.download", "now.crdownload"])
        #expect(result.item(named: "now.crdownload")?.isChecked == false)
        #expect(result.item(named: "now.crdownload")?.detail == .recentlyModified)
        #expect(result.item(named: "movie.crdownload")?.isChecked == true)
    }

    @Test("Mail attachments and device backups come unchecked; iOS updates come checked")
    func deviceFiles() async throws {
        try sandbox.file("Library/Containers/com.apple.mail/Data/Library/Mail Downloads/ABC/invoice.pdf")
        let backup = try sandbox.folder("Library/Application Support/MobileSync/Backup/00008110-0001")
        try sandbox.file(backup.appending(path: "Manifest.db"))
        let date = Date(timeIntervalSince1970: 1_765_000_000)
        let info = try PropertyListSerialization.data(fromPropertyList: ["Device Name": "iPhone de Teste", "Last Backup Date": date], format: .xml, options: 0)
        try info.write(to: backup.appending(path: "Info.plist"))
        try sandbox.file("Library/iTunes/iPhone Software Updates/iPhone_18.0_Restore.ipsw")
        try sandbox.file("Library/iTunes/iPhone Software Updates/notes.txt")

        let mail = await sandbox.scan(.mailAttachments, in: try sandbox.context())
        #expect(mail.names == ["ABC"])
        #expect(mail.items.allSatisfy { !$0.isChecked })

        let backups = await sandbox.scan(.deviceBackups, in: try sandbox.context())
        #expect(backups.items.count == 1)
        #expect(backups.items.first?.isChecked == false)
        #expect(backups.items.first?.detail == .deviceBackup(deviceName: "iPhone de Teste", date: date))

        let updates = await sandbox.scan(.iOSUpdates, in: try sandbox.context())
        #expect(updates.names == ["iPhone_18.0_Restore.ipsw"])
        #expect(updates.items.first?.isChecked == true)
    }

    @Test("Installers of installed apps come unchecked; unrelated archives don't show up")
    func installers() async throws {
        for name in ["Slack-4.36.1.dmg", "Slack notes.zip", "GoogleChrome.dmg", "Figma-universal.zip", "Unknown-2.0.dmg", "Slack.txt"] {
            try sandbox.file("Downloads/\(name)")
        }
        let apps = [
            InstalledApp(url: sandbox.url("Applications/Slack.app"), bundleIdentifier: "com.tinyspeck.slackmacgap", name: "Slack", version: "4.36"),
            InstalledApp(url: sandbox.url("Applications/Google Chrome.app"), bundleIdentifier: "com.google.Chrome", name: "Google Chrome", version: "1"),
            InstalledApp(url: sandbox.url("Applications/Figma.app"), bundleIdentifier: "com.figma.Desktop", name: "Figma", version: "1")
        ]

        let result = await sandbox.scan(.installers, in: try sandbox.context(installedApps: apps))

        #expect(result.names == ["Slack-4.36.1.dmg", "GoogleChrome.dmg", "Figma-universal.zip"])
        #expect(result.items.allSatisfy { !$0.isChecked })
        #expect(result.item(named: "Slack-4.36.1.dmg")?.detail == .installer(appName: "Slack"))
    }

    @Test("Build artifacts of projects idle for more than 30 days come unchecked; active projects and loose folders don't")
    func buildArtifacts() async throws {
        let old = Date.now.addingTimeInterval(-90 * 86_400)
        try sandbox.file("Developer/web/package.json", modified: old)
        try sandbox.file("Developer/web/node_modules/left-pad/index.js")
        try sandbox.file("Developer/web/.next/cache/x")
        try sandbox.setModified(sandbox.home("Developer/web/node_modules"), .now)
        try sandbox.file("Developer/rust/tool/Cargo.toml", modified: old)
        try sandbox.file("Developer/rust/tool/target/debug/tool")
        try sandbox.file("Developer/active/package.json")
        try sandbox.file("Developer/active/node_modules/x/index.js")
        try sandbox.file("Developer/loose/build/output.bin")
        try sandbox.file("Developer/loose/readme.txt", modified: old)
        try sandbox.file("Elsewhere/app/package.json", modified: old)
        try sandbox.file("Elsewhere/app/node_modules/x/index.js")

        let result = await sandbox.scan(.buildArtifacts, in: try sandbox.context())

        #expect(Set(result.items.map { $0.url.deletingLastPathComponent().lastPathComponent + "/" + $0.url.lastPathComponent })
            == ["web/node_modules", "web/.next", "tool/target"])
        #expect(result.items.allSatisfy { !$0.isChecked })
        if case .idleProject(let name, let days)? = result.item(named: "target")?.detail {
            #expect(name == "tool")
            #expect(days >= 89)
        } else {
            Issue.record("Missing project detail")
        }
    }

    @Test("Scanning only reads: nothing changes in the scanned tree")
    func scanningOnlyReads() async throws {
        let old = Date.now.addingTimeInterval(-90 * 86_400)
        try sandbox.file("Library/Caches/com.example.app/a")
        try sandbox.file("Library/Logs/x.log")
        try sandbox.file("Downloads/a.crdownload", modified: old)
        try sandbox.file("Developer/web/package.json", modified: old)
        try sandbox.file("Developer/web/node_modules/a.js")
        let before = try snapshot()

        let scanner = SystemJunkScanner(locations: JunkLocations(home: sandbox.home), context: try sandbox.context())
        var categories = 0
        for await _ in scanner.results() {
            categories += 1
        }

        #expect(categories == JunkCategory.allCases.count)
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
