import Foundation
import SystemTools
import Testing
@testable import Scanners

@Suite("Privacy scanner")
struct PrivacyScannerTests {
    @Test("Lists each profile and kind, without bookmarks or passwords")
    func profiles() async throws {
        let home = FileManager.default.temporaryDirectory.appending(path: "Privacy-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: home) }
        let chrome = home.appending(path: "Library/Application Support/Google/Chrome")
        for path in ["Default/History", "Default/Bookmarks", "Default/Login Data", "Profile 1/Network/Cookies", "System Profile/History"] {
            let file = chrome.appending(path: path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("x".utf8).write(to: file)
        }
        try Data(#"{"profile":{"info_cache":{"Profile 1":{"name":"Work"}}}}"#.utf8).write(to: chrome.appending(path: "Local State"))

        let items = await PrivacyScanner(home: home).scan()

        #expect(items.map(\.id) == ["chrome/Default/history", "chrome/Profile 1/cookies"])
        #expect(items.map(\.profileName) == ["Default", "Work"])
        #expect(items.flatMap(\.urls).map(\.lastPathComponent) == ["History", "Cookies"])
    }
}
