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
            let deleted = Set(plan.deletedRequests)
            let removed = report.entries.filter { $0.outcome == .removed }.map(\.request)
            phase = .finished(CleanupResult(
                report: report,
                trashedBytes: removed.filter { !deleted.contains($0) }.lazy.map(\.allocatedSize).saturatingSum(),
                deletedBytes: removed.filter(deleted.contains).lazy.map(\.allocatedSize).saturatingSum(),
                milestones: record(report)
            ))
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
        let held = plan.steps.filter(\.route.needsHoldFromSession).flatMap(\.requests)
        if !held.isEmpty {
            guard let confirmation else { return .failure(.itemsNotConfirmed) }
            do {
                try confirmation.redeem(for: held.map(\.url))
            } catch {
                return .failure(error)
            }
        }
        let total = plan.requests.count
        var entries: [RemovalReport.Entry] = []
        var isBlocked = false
        for step in plan.steps {
            guard !isBlocked else {
                entries += step.requests.entries(with: .cancelled)
                continue
            }
            let offset = entries.count
            let progress: @Sendable (RemovalProgress) -> Void = { value in
                continuation.yield(RemovalProgress(completed: offset + value.completed, total: total, current: value.current))
            }
            var applicable: [RemovalRequest] = []
            var changed: [RemovalRequest] = []
            for request in step.requests {
                if plan.stillApplies(request) {
                    applicable.append(request)
                } else {
                    changed.append(request)
                }
            }
            entries += changed.entries(with: .changedSinceScan)
            guard !applicable.isEmpty else {
                isBlocked = step.isPrerequisite
                continue
            }
            let current = CleanupStep(route: step.route, requests: applicable, isPrerequisite: step.isPrerequisite)
            do {
                let stepEntries = try await run(current, with: services, confirmation: confirmation, progress: progress)
                entries += stepEntries
                isBlocked = step.isPrerequisite && (applicable.count < step.requests.count || stepEntries.contains { $0.outcome != .removed })
            } catch {
                return .failure(error)
            }
        }
        return .success(RemovalReport(entries: entries))
    }

    private nonisolated static func run(
        _ step: CleanupStep,
        with services: CleanupServices,
        confirmation: DeletionConfirmation?,
        progress: @escaping @Sendable (RemovalProgress) -> Void
    ) async throws(PermanentDeletionError) -> [RemovalReport.Entry] {
        let requests = step.requests
        let started = RemovalProgress(completed: 0, total: requests.count, current: requests[0])
        switch step.route {
        case .trash:
            return await services.trash.moveToTrash(requests, progress: progress).entries
        case .permanent(let kind):
            guard let confirmation else { throw .itemsNotConfirmed }
            return try await services.permanent.delete(requests, kind: kind, confirmation: confirmation, progress: progress).entries
        case .trashAsAdministrator(let prompt):
            progress(started)
            return await services.administrator.moveToTrash(requests, prompt: prompt)
        case .trashWithFinder:
            progress(started)
            return await services.finder.moveToTrashReportingEachItem(requests)
        case .gitWorktree(let commonDirectory):
            var entries: [RemovalReport.Entry] = []
            for (index, request) in requests.enumerated() {
                progress(RemovalProgress(completed: index, total: requests.count, current: request))
                entries.append(RemovalReport.Entry(
                    request: request,
                    outcome: await services.worktrees.remove(request, commonDirectory: commonDirectory)
                ))
            }
            return entries
        case .unavailableSimulators:
            return await services.simulators.delete(requests, progress: progress)
        }
    }
}
