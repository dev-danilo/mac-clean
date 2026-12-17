import Foundation
import Testing
@testable import CleanCore

@Suite("Protected items")
struct ProtectedItemsStoreTests {
    let sandbox: Sandbox

    init() throws {
        sandbox = try Sandbox()
    }

    @Test("Protecting an item also protects everything inside it")
    func protectsItemAndContents() throws {
        let store = try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile)
        let folder = sandbox.home("Library/Caches/com.example.app")
        try store.protect(folder)
        #expect(store.isProtected(folder))
        #expect(store.isProtected(folder.appending(path: "cache.db")))
        #expect(store.isProtected(sandbox.home("Library/Caches/com.example.other")) == false)
    }

    @Test("Matching ignores letter case and dot-dot")
    func matchesNormalizedPaths() throws {
        let store = try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile)
        try store.protect(sandbox.home("Library/Caches/com.example.app"))
        #expect(store.isProtected(sandbox.home("library/CACHES/com.example.app/cache.db")))
        #expect(store.isProtected(sandbox.home("Documents/../Library/Caches/com.example.app")))
    }

    @Test("Protected items survive a restart")
    func persists() throws {
        let item = sandbox.home("Downloads/keep.dmg")
        try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile).protect(item)
        let reopened = try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile)
        #expect(reopened.isProtected(item))
        #expect(reopened.items.map { $0.path(percentEncoded: false) } == [item.path(percentEncoded: false)])
    }

    @Test("Protecting the same item twice keeps one entry")
    func ignoresDuplicates() throws {
        let store = try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile)
        try store.protect(sandbox.home("Downloads/keep.dmg"))
        try store.protect(sandbox.home("downloads/KEEP.dmg"))
        #expect(store.items.count == 1)
    }

    @Test("Removing the protection brings the item back")
    func unprotects() throws {
        let store = try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile)
        let item = sandbox.home("Downloads/keep.dmg")
        try store.protect(item)
        try store.unprotect(item)
        #expect(store.isProtected(item) == false)
        #expect(try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile).items.isEmpty)
    }

    @Test("Protection of an item that no longer exists can still be removed")
    func unprotectsMissingItem() throws {
        let store = try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile)
        let item = sandbox.home("Downloads/gone.dmg")
        try sandbox.makeFile(item)
        try store.protect(item)
        try FileManager.default.removeItem(at: item)
        try store.unprotect(try #require(store.items.first))
        #expect(store.items.isEmpty)
    }

    @Test("A damaged file is reported instead of silently dropping the protections")
    func refusesDamagedFile() throws {
        try sandbox.makeFile(sandbox.protectedItemsFile)
        #expect(throws: DecodingError.self) {
            try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile)
        }
    }

    @Test("The removal policy refuses protected items and the folders that hold them")
    func policyRefusesProtectedItems() throws {
        let policy = try sandbox.policy()
        let folder = sandbox.home("Library/Caches/com.example.app")
        try policy.protectedItems.protect(folder.appending(path: "keep"))
        #expect(policy.verdict(for: folder.appending(path: "keep/data")) == .refused(.protectedByUser))
        #expect(policy.verdict(for: folder) == .refused(.protectedByUser))
        #expect(policy.verdict(for: folder.appending(path: "other")).isAllowed)
    }

    @Test("The removal policy refuses a link that points at a protected item")
    func policyRefusesLinkToProtectedItem() throws {
        let policy = try sandbox.policy()
        let thesis = sandbox.home("Documents/Thesis")
        try sandbox.makeFolder(thesis)
        try policy.protectedItems.protect(thesis)
        let link = try sandbox.makeSymlink(sandbox.home("Downloads/shortcut"), to: thesis)
        #expect(policy.verdict(for: link) == .refused(.protectedByUser))
    }

    @Test("Matching folds names the way APFS does")
    func matchesFoldedNames() throws {
        let store = try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile)
        try store.protect(sandbox.home("Documents/Thesis"))
        #expect(store.isProtected(sandbox.home("Documents/The\u{017F}is")))
    }

    @Test("A combining mark right after a slash still counts as inside a protected item")
    func combiningMarkInsideProtectedItem() throws {
        let store = try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile)
        try store.protect(sandbox.home("Documents/Thesis"))
        #expect(store.isProtected(sandbox.home("Documents/Thesis/\u{301}draft")))
    }

    @Test("The guard wins over the protection list")
    func guardComesFirst() throws {
        let policy = try sandbox.policy()
        let keychains = sandbox.home("Library/Keychains")
        try policy.protectedItems.protect(keychains)
        #expect(policy.verdict(for: keychains) == .refused(.keychains))
    }
}
