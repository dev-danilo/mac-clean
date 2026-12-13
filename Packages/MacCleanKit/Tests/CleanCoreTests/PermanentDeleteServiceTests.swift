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
        inspector = FakeInspector(volumes: [FakeInspector.volume(FakeInspector.trimmed(externalRoot))])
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

    @Test("Empties items from the Trash after a full hold")
    func emptiesTrash() async throws {
        let item = try sandbox.makeFile(sandbox.userTrash.appending(path: "old.zip"))
        let report = try await service().delete(
            [RemovalRequest(url: item, allocatedSize: 64)], kind: .trashContents, confirmation: held([item])
        )
        #expect(report.entries.map(\.outcome) == [.removed])
        #expect(!sandbox.exists(item))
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
            [RemovalRequest(url: item, allocatedSize: 8)], kind: .externalVolumeJunk, confirmation: held([item])
        )
        #expect(report.entries.map(\.outcome) == [.removed])
        #expect(!sandbox.exists(item))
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
        ("Downloads/file.zip", PermanentDeletionKind.trashContents),
        (".Trash/folder/nested.zip", .trashContents),
        ("Library/Caches/com.example.app/a.cache", .externalVolumeJunk)
    ])
    func refusesIneligibleItems(path: String, kind: PermanentDeletionKind) async throws {
        let item = try sandbox.makeFile(sandbox.home(path))
        let trashItem = try sandbox.makeFile(sandbox.userTrash.appending(path: "fine.zip"))
        await #expect(throws: PermanentDeletionError.self) {
            try await service().delete(
                [RemovalRequest(url: trashItem, allocatedSize: 1), RemovalRequest(url: item, allocatedSize: 1)],
                kind: kind,
                confirmation: held([trashItem, item])
            )
        }
        #expect(sandbox.exists(item))
        #expect(sandbox.exists(trashItem))
    }

    @Test("The guard still applies to permanent deletion")
    func guardApplies() async throws {
        let report = try await service().delete(
            [RemovalRequest(url: externalRoot, allocatedSize: 1)], kind: .externalVolumeJunk, confirmation: held([externalRoot])
        )
        #expect(report.entries.map(\.outcome) == [.refused(.volumeRoot)])
        #expect(sandbox.exists(externalRoot))
    }
}
