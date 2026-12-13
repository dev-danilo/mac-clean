import Foundation

public struct TrashService: Sendable {
    private let policy: RemovalPolicy
    private let remover: any FileRemoving

    public init(policy: RemovalPolicy, remover: any FileRemoving = SystemFileRemover()) {
        self.policy = policy
        self.remover = remover
    }

    @concurrent
    public func moveToTrash(_ requests: [RemovalRequest]) async -> RemovalReport {
        RemovalReport(entries: requests.map { request in
            RemovalReport.Entry(request: request, outcome: outcome(for: request))
        })
    }

    private func outcome(for request: RemovalRequest) -> RemovalOutcome {
        guard !Task.isCancelled else { return .cancelled }
        switch policy.verdict(for: request.url) {
        case .refused(let reason):
            return .refused(reason)
        case .allowed(let location):
            do {
                try remover.moveToTrash(location)
                return .removed
            } catch {
                return .failed(error.localizedDescription)
            }
        }
    }
}
