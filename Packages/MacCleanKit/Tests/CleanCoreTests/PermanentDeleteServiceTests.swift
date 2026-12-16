import Foundation
import Testing
@testable import CleanCore

@Suite("Permanent deletion")
struct PermanentDeleteServiceTests {
    let sandbox: Sandbox
    let externalRoot: URL
    let inspector: FakeInspector

    init() throws {
        sandbox = try Sandbox()
        externalRoot = sandbox.url("Ext")
        try FileManager.default.createDirectory(at: externalRoot, withIntermediateDirectories: true)
        inspector = FakeInspector(volumes: [FakeInspector.volume(FakeInspector.trimmed(externalRoot), identity: "ext")])
    }

    private func service() throws -> PermanentDeleteService {
        PermanentDeleteService(
            policy: try sandbox.policy(inspector),
            userTrash: sandbox.userTrash,
            userID: 501,
            inspector: inspector,
            remover: FakeRemover(trash: sandbox.url("Unused"))
        )
    }

    private func held(_ urls: [URL], for duration: Duration = DeletionConfirmation.requiredHold) -> DeletionConfirmation {
        DeletionConfirmation(items: urls, gesture: .held(duration))
    }

    @Test("Checks each item again right before deleting it")
    func checksAgainBeforeDeleting() async throws {
        let first = try sandbox.makeFile(sandbox.userTrash.appending(path: "a.zip"))
        let second = try sandbox.makeFile(sandbox.userTrash.appending(path: "b.zip"))
        let keychains = try sandbox.makeFile(sandbox.home("Library/Keychains/login.keychain-db"))
        let swap = sandbox
        let report = try await service().delete(
            [RemovalRequest(url: first, allocatedSize: 1), RemovalRequest(url: second, allocatedSize: 1)],
            kind: .trashContents,
            confirmation: held([first, second])
        ) { progress in
            guard progress.completed == 1 else { return }
            try? FileManager.default.removeItem(at: second)
            _ = try? swap.makeSymlink(second, to: keychains.deletingLastPathComponent())
        }
        #expect(report.entries.map(\.outcome) == [.removed, .refused(.keychains)])
        #expect(sandbox.exists(keychains))
    }

    @Test("Empties items from the Trash after a full hold")
    func emptiesTrash() async throws {
        let item = try sandbox.makeFile(sandbox.userTrash.appending(path: "old.zip"))
        let report = try await service().delete(
            [RemovalRequest(url: item, allocatedSize: 64)], kind: .trashContents, confirmation: held([item])
        )
        #expect(report.entries.map(\.outcome) == [.removed])
        #expect(sandbox.exists(item) == false)
    }

    @Test("Accepts the Trash of an external disk")
    func emptiesExternalTrash() async throws {
        let item = try sandbox.makeFile(externalRoot.appending(path: ".Trashes/501/old.mov"))
        let report = try await service().delete(
            [RemovalRequest(url: item, allocatedSize: 64)], kind: .trashContents, confirmation: held([item])
        )
        #expect(report.entries.map(\.outcome) == [.removed])
    }

    @Test("Deletes junk on an external disk")
    func deletesExternalJunk() async throws {
        let item = try sandbox.makeFile(externalRoot.appending(path: "Junk/.DS_Store"))
        let report = try await service().delete(
            [RemovalRequest(url: item, allocatedSize: 8)], kind: .externalVolumeJunk(volume: "ext"), confirmation: held([item])
        )
        #expect(report.entries.map(\.outcome) == [.removed])
        #expect(sandbox.exists(item) == false)
    }

    @Test("A metadata file that the system already removed does not stop the rest")
    func vanishedMetadata() async throws {
        let gone = externalRoot.appending(path: "Junk/._gone")
        let item = try sandbox.makeFile(externalRoot.appending(path: "Junk/._kept"))
        let report = try await service().delete(
            [gone, item].map { RemovalRequest(url: $0, allocatedSize: 8) }, kind: .externalVolumeJunk(volume: "ext"), confirmation: held([gone, item])
        )
        #expect(report.entries.map(\.outcome) == [.removed, .removed])
        #expect(sandbox.exists(item) == false)
    }

    @Test("Another disk at the same place, or another user's Trash of the disk, is refused")
    func wrongDiskOrUser() async throws {
        let metadata = try sandbox.makeFile(externalRoot.appending(path: "Junk/._a"))
        let foreign = try sandbox.makeFile(externalRoot.appending(path: ".Trashes/502/old.mov"))
        for (url, volume) in [(metadata, "other"), (foreign, "ext")] {
            await #expect(throws: PermanentDeletionError.self) {
                _ = try await service().delete(
                    [RemovalRequest(url: url, allocatedSize: 1)], kind: .externalVolumeJunk(volume: volume), confirmation: held([url])
                )
            }
            #expect(sandbox.exists(url))
        }
    }

    @Test("A short hold deletes nothing")
    func shortHold() async throws {
        let item = try sandbox.makeFile(sandbox.userTrash.appending(path: "old.zip"))
        await #expect(throws: PermanentDeletionError.holdTooShort) {
            try await service().delete(
                [RemovalRequest(url: item, allocatedSize: 1)], kind: .trashContents, confirmation: held([item], for: .seconds(1))
            )
        }
        #expect(sandbox.exists(item))
    }

    @Test("The accessible dialog replaces the hold")
    func accessibleDialog() async throws {
        let item = try sandbox.makeFile(sandbox.userTrash.appending(path: "old.zip"))
        let confirmation = DeletionConfirmation(items: [item], gesture: .confirmedInAccessibleDialog)
        let report = try await service().delete([RemovalRequest(url: item, allocatedSize: 1)], kind: .trashContents, confirmation: confirmation)
        #expect(report.removedCount == 1)
    }

    @Test("A confirmation works only once")
    func singleUse() async throws {
        let first = try sandbox.makeFile(sandbox.userTrash.appending(path: "a.zip"))
        let second = try sandbox.makeFile(sandbox.userTrash.appending(path: "b.zip"))
        let confirmation = held([first, second])
        let service = try service()
        _ = try await service.delete([RemovalRequest(url: first, allocatedSize: 1)], kind: .trashContents, confirmation: confirmation)
        await #expect(throws: PermanentDeletionError.alreadyUsed) {
            try await service.delete([RemovalRequest(url: second, allocatedSize: 1)], kind: .trashContents, confirmation: confirmation)
        }
        #expect(sandbox.exists(second))
    }

    @Test("An old confirmation expires")
    func expires() async throws {
        let item = try sandbox.makeFile(sandbox.userTrash.appending(path: "old.zip"))
        let confirmation = DeletionConfirmation(
            items: [item], gesture: .held(.seconds(2)), issuedAt: .now - DeletionConfirmation.lifetime - .seconds(1)
        )
        await #expect(throws: PermanentDeletionError.expired) {
            try await service().delete([RemovalRequest(url: item, allocatedSize: 1)], kind: .trashContents, confirmation: confirmation)
        }
        #expect(sandbox.exists(item))
    }

    @Test("Items the user did not confirm are not deleted")
    func unconfirmedItems() async throws {
        let confirmed = try sandbox.makeFile(sandbox.userTrash.appending(path: "a.zip"))
        let other = try sandbox.makeFile(sandbox.userTrash.appending(path: "b.zip"))
        await #expect(throws: PermanentDeletionError.itemsNotConfirmed) {
            try await service().delete(
                [RemovalRequest(url: confirmed, allocatedSize: 1), RemovalRequest(url: other, allocatedSize: 1)],
                kind: .trashContents,
                confirmation: held([confirmed])
            )
        }
        #expect(sandbox.exists(confirmed))
        #expect(sandbox.exists(other))
    }

    @Test("Refuses the whole batch when one item is outside the allowed kind", arguments: [
        ("Users/me/Downloads/file.zip", PermanentDeletionKind.trashContents),
        ("Users/me/.Trash/folder/nested.zip", .trashContents),
        ("Users/me/Library/Caches/com.example.app/a.cache", .externalVolumeJunk(volume: "ext")),
        ("Ext/Movies/.Trashes/501/film.mov", .trashContents),
        ("Ext/Movies/film.mov", .externalVolumeJunk(volume: "ext")),
        ("Ext/._Backup/", .externalVolumeJunk(volume: "ext"))
    ])
    func refusesIneligibleItems(path: String, kind: PermanentDeletionKind) async throws {
        let item = path.hasSuffix("/")
            ? try sandbox.makeFolder(sandbox.url(String(path.dropLast())))
            : try sandbox.makeFile(sandbox.url(path))
        let eligible = try sandbox.makeFile(
            kind == .trashContents ? sandbox.userTrash.appending(path: "fine.zip") : externalRoot.appending(path: "._fine.jpg")
        )
        let error = await #expect(throws: PermanentDeletionError.self) {
            try await service().delete(
                [RemovalRequest(url: eligible, allocatedSize: 1), RemovalRequest(url: item, allocatedSize: 1)],
                kind: kind,
                confirmation: held([eligible, item])
            )
        }
        #expect(error == .ineligible(item))
        #expect(sandbox.exists(item))
        #expect(sandbox.exists(eligible))
    }

    @Test("Deletes the disk's own junk on an external disk", arguments: [".DS_Store", "Photos/._IMG_0001.jpg", ".Trashes/501/old.mov"])
    func externalJunkKinds(path: String) async throws {
        let item = try sandbox.makeFile(externalRoot.appending(path: path))
        let report = try await service().delete(
            [RemovalRequest(url: item, allocatedSize: 1)], kind: .externalVolumeJunk(volume: "ext"), confirmation: held([item])
        )
        #expect(report.entries.map(\.outcome) == [.removed])
    }

    @Test("The guard still applies to permanent deletion")
    func guardApplies() async throws {
        let report = try await service().delete(
            [RemovalRequest(url: externalRoot, allocatedSize: 1)], kind: .externalVolumeJunk(volume: "ext"), confirmation: held([externalRoot])
        )
        #expect(report.entries.map(\.outcome) == [.refused(.volumeRoot)])
        #expect(sandbox.exists(externalRoot))
    }
}
