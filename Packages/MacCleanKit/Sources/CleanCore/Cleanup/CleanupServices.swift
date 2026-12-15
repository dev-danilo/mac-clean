import Foundation
import SystemTools

public struct CleanupServices: Sendable {
    public let trash: TrashService
    public let permanent: PermanentDeleteService
    public let ledger: SpaceLedger
    let administrator: PrivilegedRunner
    let finder: FinderTrash
    let worktrees: WorktreeRemover
    let simulators: SimulatorCleaner

    public init(policy: RemovalPolicy, userTrash: URL, ledger: SpaceLedger, xcodeCandidates: @escaping @Sendable () -> [URL]) {
        let locateTools: @Sendable () async -> DeveloperTools = { await DeveloperTools.locate(xcodeCandidates: xcodeCandidates()) }
        self.init(
            trash: TrashService(policy: policy),
            permanent: PermanentDeleteService(policy: policy, userTrash: userTrash),
            ledger: ledger,
            administrator: PrivilegedRunner(policy: policy, userTrash: userTrash),
            finder: FinderTrash(policy: policy),
            worktrees: WorktreeRemover(policy: policy, locateTools: locateTools),
            simulators: SimulatorCleaner(policy: policy, locateTools: locateTools)
        )
    }

    init(
        trash: TrashService,
        permanent: PermanentDeleteService,
        ledger: SpaceLedger,
        administrator: PrivilegedRunner,
        finder: FinderTrash,
        worktrees: WorktreeRemover,
        simulators: SimulatorCleaner
    ) {
        self.trash = trash
        self.permanent = permanent
        self.ledger = ledger
        self.administrator = administrator
        self.finder = finder
        self.worktrees = worktrees
        self.simulators = simulators
    }
}
