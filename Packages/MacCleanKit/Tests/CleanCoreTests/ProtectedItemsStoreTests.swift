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
        #expect(!store.isProtected(sandbox.home("Library/Caches/com.example.other")))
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
        #expect(!store.isProtected(item))
        #expect(try ProtectedItemsStore(fileURL: sandbox.protectedItemsFile).items.isEmpty)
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

    @Test("The guard wins over the protection list")
    func guardComesFirst() throws {
        let policy = try sandbox.policy()
        let keychains = sandbox.home("Library/Keychains")
        try policy.protectedItems.protect(keychains)
        #expect(policy.verdict(for: keychains) == .refused(.keychains))
    }
}
