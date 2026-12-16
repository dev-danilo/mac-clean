import Darwin
import Foundation

public struct PermanentDeleteService: Sendable {
    private let policy: RemovalPolicy
    private let userTrash: URL
    private let userID: uid_t
    private let inspector: any FileSystemInspecting
    private let remover: any FileRemoving

    public init(policy: RemovalPolicy, userTrash: URL) {
        self.init(policy: policy, userTrash: userTrash, userID: getuid(), inspector: SystemFileInspector(), remover: SystemFileRemover())
    }

    init(
        policy: RemovalPolicy,
        userTrash: URL,
        userID: uid_t,
        inspector: any FileSystemInspecting,
        remover: any FileRemoving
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
            return RemovalReport.Entry(request: request, outcome: outcome(for: request, approved: verdict, kind: kind))
        })
    }

    private func outcome(for request: RemovalRequest, approved: GuardVerdict, kind: PermanentDeletionKind) -> RemovalOutcome {
        switch approved {
        case .refused(let reason):
            return .refused(reason)
        case .allowed(let approvedLocation):
            guard !Task.isCancelled else { return .cancelled }
            let location: URL
            switch policy.verdict(for: request.url) {
            case .refused(let reason):
                return .refused(reason)
            case .allowed(let current):
                location = current
            }
            guard location == approvedLocation, isEligible(location, for: kind) else { return .refused(.invalidPath) }
            do {
                try remover.removePermanently(location)
                return .removed
            } catch let error as CocoaError where error.code == .fileNoSuchFile && kind != .trashContents {
                return .removed
            } catch {
                return .failed(error.localizedDescription)
            }
        }
    }

    private func isEligible(_ location: URL, for kind: PermanentDeletionKind) -> Bool {
        guard let item = NormalizedPath(resolving: location), let volume = inspector.volume(containing: location) else { return false }
        let volumeTrash = NormalizedPath(resolving: volume.root).map { NormalizedPath($0.path == "/" ? "/.Trashes" : $0.path + "/.Trashes") }
        switch kind {
        case .trashContents:
            if let trash = NormalizedPath(resolving: userTrash), item.parentKey == trash.key {
                return true
            }
            guard let volumeTrash else { return false }
            return item.parentKey == NormalizedPath(volumeTrash.path + "/\(userID)").key
        case .externalVolumeJunk(let scanned):
            guard !volume.isBootVolume, volume.identity == scanned else { return false }
            if let volumeTrash, item.isDescendant(of: volumeTrash) {
                return item.isDescendant(of: NormalizedPath(volumeTrash.path + "/\(userID)"))
            }
            let name = item.nameKeys.last ?? ""
            return (name == ".ds_store" || name.hasPrefix("._")) && isMissingOrNotDirectory(location)
        }
    }

    private func isMissingOrNotDirectory(_ location: URL) -> Bool {
        var info = stat()
        guard lstat(location.path(percentEncoded: false), &info) == 0 else { return errno == ENOENT }
        return info.st_mode & S_IFMT != S_IFDIR
    }
}
