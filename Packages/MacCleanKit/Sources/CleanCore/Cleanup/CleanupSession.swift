import Foundation
import Observation

@MainActor
@Observable
public final class CleanupSession: Identifiable {
    public enum Phase: Equatable {
        case confirming
        case running
        case finished(CleanupResult)
        case failed(PermanentDeletionError)
    }

    public let plan: CleanupPlan
    public private(set) var phase = Phase.confirming
    public private(set) var progress: RemovalProgress?

    @ObservationIgnored private let services: CleanupServices
    @ObservationIgnored private var task: Task<Void, Never>?

    public init(plan: CleanupPlan, services: CleanupServices) {
        self.plan = plan
        self.services = services
    }

    public func start(confirmation: DeletionConfirmation? = nil) {
        guard phase == .confirming, task == nil else { return }
        phase = .running
        task = Task { await run(confirmation: confirmation) }
    }

    public func stop() {
        task?.cancel()
    }

    public func waitUntilDone() async {
        await task?.value
    }

    private func run(confirmation: DeletionConfirmation?) async {
        let (stream, continuation) = AsyncStream.makeStream(of: RemovalProgress.self, bufferingPolicy: .bufferingNewest(1))
        async let outcome = Self.remove(plan, with: services, confirmation: confirmation, reporting: continuation)
        for await value in stream {
            progress = value
        }
        switch await outcome {
        case .success(let report):
            phase = .finished(CleanupResult(report: report, milestones: record(report)))
        case .failure(let error):
            phase = .failed(error)
        }
    }

    private func record(_ report: RemovalReport) -> [SpaceMilestone] {
        guard let channel = plan.channel else { return [] }
        return (try? services.ledger.record(report.removedBytes, for: channel)) ?? []
    }

    private nonisolated static func remove(
        _ plan: CleanupPlan,
        with services: CleanupServices,
        confirmation: DeletionConfirmation?,
        reporting continuation: AsyncStream<RemovalProgress>.Continuation
    ) async -> Result<RemovalReport, PermanentDeletionError> {
        defer { continuation.finish() }
        let progress: @Sendable (RemovalProgress) -> Void = { continuation.yield($0) }
        switch plan.destination {
        case .trash:
            return .success(await services.trash.moveToTrash(plan.requests, progress: progress))
        case .permanent(let kind):
            guard let confirmation else { return .failure(.itemsNotConfirmed) }
            do {
                return .success(try await services.permanent.delete(
                    plan.requests, kind: kind, confirmation: confirmation, progress: progress
                ))
            } catch {
                return .failure(error)
            }
        }
    }
}
