import Foundation
import Testing
import CleanCore

@MainActor
@Suite("Cleanup session")
struct CleanupSessionTests {
    let sandbox: Sandbox
    let services: CleanupServices

    init() throws {
        sandbox = try Sandbox()
        let policy = try sandbox.policy()
        let remover = FakeRemover(trash: sandbox.url("FakeTrash"))
        services = CleanupServices(
            trash: TrashService(policy: policy, remover: remover),
            permanent: PermanentDeleteService(
                policy: policy, userTrash: sandbox.userTrash, userID: 501, inspector: FakeInspector(), remover: remover
            ),
            ledger: try SpaceLedger(fileURL: sandbox.url("ledger.json"))
        )
    }

    private func caches(_ count: Int) throws -> [RemovalRequest] {
        try (0..<count).map { index in
            RemovalRequest(
                url: try sandbox.makeFile(sandbox.home("Library/Caches/com.example.app/\(index).cache")),
                allocatedSize: 1_000
            )
        }
    }

    @Test("Moves the plan to the Trash, reports each item and records the space")
    func trashFlow() async throws {
        let keychain = try sandbox.makeFile(sandbox.home("Library/Keychains/login.keychain-db"))
        let requests = try caches(3) + [RemovalRequest(url: keychain, allocatedSize: 50)]
        let session = CleanupSession(
            plan: CleanupPlan(requests: requests, destination: .trash, channel: .systemJunk),
            services: services
        )
        #expect(session.phase == .confirming)
        session.start()
        #expect(session.phase == .running)
        await session.waitUntilDone()

        guard case .finished(let result) = session.phase else {
            Issue.record("Expected a finished session, got \(session.phase)")
            return
        }
        #expect(result.report.removedCount == 3)
        #expect(result.report.entries.last?.outcome == .refused(.keychains))
        #expect(result.report.removedBytes == 3_000)
        #expect(services.ledger.bytes(for: .systemJunk) == 3_000)
        #expect(session.progress?.total == 4)
        #expect(sandbox.exists(keychain))
    }

    @Test("A plan without a channel does not touch the ledger")
    func noChannel() async throws {
        let session = CleanupSession(plan: CleanupPlan(requests: try caches(1), destination: .trash, channel: nil), services: services)
        session.start()
        await session.waitUntilDone()
        #expect(services.ledger.totalBytes == 0)
    }

    @Test("Stopping leaves the rest in place, counted as cancelled")
    func stopping() async throws {
        let requests = try caches(2_000)
        let session = CleanupSession(plan: CleanupPlan(requests: requests, destination: .trash, channel: nil), services: services)
        session.start()
        session.stop()
        await session.waitUntilDone()
        guard case .finished(let result) = session.phase else {
            Issue.record("Expected a finished session, got \(session.phase)")
            return
        }
        let cancelled = result.report.entries.count { $0.outcome == .cancelled }
        #expect(cancelled > 0)
        #expect(result.report.removedCount + cancelled == requests.count)
        #expect(requests.count { sandbox.exists($0.url) } == cancelled)
    }

    @Test("Permanent deletion without a confirmation removes nothing")
    func permanentWithoutConfirmation() async throws {
        let item = try sandbox.makeFile(sandbox.userTrash.appending(path: "old.zip"))
        let session = CleanupSession(
            plan: CleanupPlan(requests: [RemovalRequest(url: item, allocatedSize: 1)], destination: .permanent(.trashContents), channel: .trash),
            services: services
        )
        session.start()
        await session.waitUntilDone()
        #expect(session.phase == .failed(.itemsNotConfirmed))
        #expect(sandbox.exists(item))
    }

    @Test("Permanent deletion refuses a hold that was too short")
    func permanentWithShortHold() async throws {
        let item = try sandbox.makeFile(sandbox.userTrash.appending(path: "old.zip"))
        let session = CleanupSession(
            plan: CleanupPlan(requests: [RemovalRequest(url: item, allocatedSize: 1)], destination: .permanent(.trashContents), channel: .trash),
            services: services
        )
        session.start(confirmation: DeletionConfirmation(items: [item], gesture: .held(.milliseconds(400))))
        await session.waitUntilDone()
        #expect(session.phase == .failed(.holdTooShort))
        #expect(sandbox.exists(item))
    }

    @Test("Permanent deletion confirmed in the accessible dialog goes through")
    func permanentFromDialog() async throws {
        let item = try sandbox.makeFile(sandbox.userTrash.appending(path: "old.zip"))
        let session = CleanupSession(
            plan: CleanupPlan(requests: [RemovalRequest(url: item, allocatedSize: 1)], destination: .permanent(.trashContents), channel: .trash),
            services: services
        )
        session.start(confirmation: DeletionConfirmation(items: [item], gesture: .confirmedInAccessibleDialog))
        await session.waitUntilDone()
        guard case .finished(let result) = session.phase else {
            Issue.record("Expected a finished session, got \(session.phase)")
            return
        }
        #expect(result.report.removedCount == 1)
        #expect(!sandbox.exists(item))
    }

    @Test("A session starts only once")
    func startsOnce() async throws {
        let session = CleanupSession(plan: CleanupPlan(requests: try caches(1), destination: .trash, channel: .systemJunk), services: services)
        session.start()
        session.start()
        await session.waitUntilDone()
        #expect(services.ledger.bytes(for: .systemJunk) == 1_000)
    }

    @Test("Crossing a milestone is reported")
    func milestones() async throws {
        let request = RemovalRequest(url: try sandbox.makeFile(sandbox.home("Library/Caches/com.example.app/big.cache")), allocatedSize: 10_000_000_000)
        let session = CleanupSession(plan: CleanupPlan(requests: [request], destination: .trash, channel: .systemJunk), services: services)
        session.start()
        await session.waitUntilDone()
        guard case .finished(let result) = session.phase else {
            Issue.record("Expected a finished session, got \(session.phase)")
            return
        }
        #expect(result.milestones == [.tenGigabytes])
    }
}
