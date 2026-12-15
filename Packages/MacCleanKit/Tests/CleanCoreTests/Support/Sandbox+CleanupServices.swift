import Foundation
import SystemTools
@testable import CleanCore

extension Sandbox {
    func cleanupServices(
        administrator: FakeScriptRunner = FakeScriptRunner(output: ""),
        finder: FakeScriptRunner = FakeScriptRunner(output: ""),
        runner: any ToolRunning = FakeToolRunner(),
        tools: DeveloperTools = DeveloperTools(git: nil, simctl: nil)
    ) throws -> CleanupServices {
        let policy = try policy()
        let remover = FakeRemover(trash: url("FakeTrash"))
        return CleanupServices(
            trash: TrashService(policy: policy, remover: remover),
            permanent: PermanentDeleteService(policy: policy, userTrash: userTrash, userID: 501, inspector: FakeInspector(), remover: remover),
            ledger: try SpaceLedger(fileURL: url("ledger.json")),
            administrator: PrivilegedRunner(policy: policy, userTrash: userTrash, scriptRunner: administrator),
            finder: FinderTrash(policy: policy, scriptRunner: finder),
            worktrees: WorktreeRemover(policy: policy, runner: runner, locateTools: { tools }),
            simulators: SimulatorCleaner(policy: policy, runner: runner, locateTools: { tools })
        )
    }
}
