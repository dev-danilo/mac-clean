import Foundation
import Testing
@testable import CleanCore

@Suite("Trash service")
struct TrashServiceTests {
    let sandbox: Sandbox
    let fakeTrash: URL

    init() throws {
        sandbox = try Sandbox()
        fakeTrash = sandbox.url("FakeTrash")
    }

    private func service() throws -> TrashService {
        TrashService(policy: try sandbox.policy(), remover: FakeRemover(trash: fakeTrash))
    }

    @Test("Moves allowed items and reports the space")
    func movesAllowedItems() async throws {
        let first = try sandbox.makeFile(sandbox.home("Library/Caches/com.example.app/a.cache"))
        let second = try sandbox.makeFile(sandbox.home("Library/Logs/b.log"))
        let report = try await service().moveToTrash([
            RemovalRequest(url: first, allocatedSize: 4096),
            RemovalRequest(url: second, allocatedSize: 8192)
        ])
        #expect(report.entries.map(\.outcome) == [.removed, .removed])
        #expect(report.removedBytes == 12_288)
        #expect(sandbox.exists(first) == false)
        #expect(sandbox.exists(second) == false)
        #expect(try FileManager.default.contentsOfDirectory(atPath: fakeTrash.path(percentEncoded: false)).count == 2)
    }

    @Test("Refuses guarded items without touching them")
    func refusesGuardedItems() async throws {
        let keychain = try sandbox.makeFile(sandbox.home("Library/Keychains/login.keychain-db"))
        let report = try await service().moveToTrash([RemovalRequest(url: keychain, allocatedSize: 100)])
        #expect(report.entries.map(\.outcome) == [.refused(.keychains)])
        #expect(report.removedBytes == 0)
        #expect(sandbox.exists(keychain))
    }

    @Test("Refuses items the user protected")
    func refusesProtectedItems() async throws {
        let item = try sandbox.makeFile(sandbox.home("Downloads/keep.dmg"))
        let policy = try sandbox.policy()
        try policy.protectedItems.protect(item)
        let report = await TrashService(policy: policy, remover: FakeRemover(trash: fakeTrash))
            .moveToTrash([RemovalRequest(url: item, allocatedSize: 1)])
        #expect(report.entries.map(\.outcome) == [.refused(.protectedByUser)])
        #expect(sandbox.exists(item))
    }

    @Test("Reports a failure item by item and keeps going")
    func reportsFailures() async throws {
        let missing = sandbox.home("Library/Caches/com.example.app/missing.cache")
        let present = try sandbox.makeFile(sandbox.home("Library/Caches/com.example.app/present.cache"))
        let report = try await service().moveToTrash([
            RemovalRequest(url: missing, allocatedSize: 10),
            RemovalRequest(url: present, allocatedSize: 20)
        ])
        #expect(report.failedCount == 1)
        #expect(report.entries[1].outcome == .removed)
        #expect(report.removedBytes == 20)
    }

    @Test("Moves the item that was judged, not the path the caller wrote")
    func movesNormalizedItem() async throws {
        let item = try sandbox.makeFile(sandbox.home("Library/Caches/com.example.app/a.cache"))
        let indirect = sandbox.home("Documents/../Library/Caches/com.example.app/a.cache")
        let report = try await service().moveToTrash([RemovalRequest(url: indirect, allocatedSize: 1)])
        #expect(report.entries.map(\.outcome) == [.removed])
        #expect(sandbox.exists(item) == false)
    }

    @Test("Reports progress item by item")
    func reportsProgress() async throws {
        let first = try sandbox.makeFile(sandbox.home("Library/Caches/com.example.app/a.cache"))
        let second = try sandbox.makeFile(sandbox.home("Library/Caches/com.example.app/b.cache"))
        let recorder = ProgressLog()
        _ = try await service().moveToTrash(
            [RemovalRequest(url: first, allocatedSize: 1), RemovalRequest(url: second, allocatedSize: 2)],
            progress: recorder.append
        )
        #expect(recorder.values.map(\.completed) == [0, 1])
        #expect(recorder.values.map(\.current.url) == [first, second])
        #expect(recorder.values.allSatisfy { $0.total == 2 })
    }

    @Test("Stops at cancellation")
    func stopsWhenCancelled() async throws {
        let item = try sandbox.makeFile(sandbox.home("Library/Caches/com.example.app/a.cache"))
        let service = try service()
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await service.moveToTrash([RemovalRequest(url: item, allocatedSize: 1)])
        }
        let report = await task.value
        #expect(report.entries.map(\.outcome) == [.cancelled])
        #expect(sandbox.exists(item))
    }
}
