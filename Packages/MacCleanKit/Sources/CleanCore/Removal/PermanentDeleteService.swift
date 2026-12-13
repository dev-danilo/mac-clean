import Darwin
import Foundation

public struct PermanentDeleteService: Sendable {
    private let policy: RemovalPolicy
    private let userTrash: URL
    private let userID: uid_t
    private let inspector: any FileSystemInspecting
    private let remover: any FileRemoving

    public init(
        policy: RemovalPolicy,
        userTrash: URL,
        userID: uid_t = getuid(),
        inspector: any FileSystemInspecting = SystemFileInspector(),
        remover: any FileRemoving = SystemFileRemover()
    ) {
        self.policy = policy
        self.userTrash = userTrash
        self.userID = userID
        self.inspector = inspector
        self.remover = remover
    }

    @concurrent
    public func delete(
        _ requests: [RemovalRequest],
        kind: PermanentDeletionKind,
        confirmation: DeletionConfirmation,
        progress: @Sendable (RemovalProgress) -> Void = { _ in }
    ) async throws(PermanentDeletionError) -> RemovalReport {
        try confirmation.redeem(for: requests.map(\.url))
        let verdicts = requests.map { policy.verdict(for: $0.url) }
        for case .allowed(let location) in verdicts where !isEligible(location, for: kind) {
            throw .ineligible(location)
        }
        return RemovalReport(entries: zip(requests, verdicts).enumerated().map { index, pair in
            let (request, verdict) = pair
            progress(RemovalProgress(completed: index, total: requests.count, current: request))
            return RemovalReport.Entry(request: request, outcome: outcome(for: verdict))
        })
    }

    private func outcome(for verdict: GuardVerdict) -> RemovalOutcome {
        switch verdict {
        case .refused(let reason):
            return .refused(reason)
        case .allowed(let location):
            guard !Task.isCancelled else { return .cancelled }
            do {
                try remover.removePermanently(location)
                return .removed
            } catch {
                return .failed(error.localizedDescription)
            }
        }
    }

    private func isEligible(_ location: URL, for kind: PermanentDeletionKind) -> Bool {
        switch kind {
        case .trashContents:
            isDirectlyInsideTrash(location)
        case .externalVolumeJunk:
            inspector.volume(containing: location)?.isBootVolume == false
        }
    }

    private func isDirectlyInsideTrash(_ location: URL) -> Bool {
        guard let item = NormalizedPath(resolving: location) else { return false }
        if let trash = NormalizedPath(resolving: userTrash), item.parentKey == trash.key {
            return true
        }
        let names = item.nameKeys
        guard names.count >= 3 else { return false }
        return names[names.count - 2] == "\(userID)" && names[names.count - 3] == ".trashes"
    }
}
