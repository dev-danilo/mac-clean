import Foundation
import SystemTools

extension SystemJunkScanner {
    func aiTools() async -> ([JunkCandidate], JunkNotice?) {
        let caches = aiAppCaches()
        let folders = WorktreeFinder(locations: locations).worktrees()
        guard !folders.isEmpty else { return (caches, nil) }
        guard let git = context.tools.git else { return (caches, .needsCommandLineTools) }
        let inspector = WorktreeInspector(git: git, runner: context.runner, processes: context.processes, now: context.now)
        var worktrees: [JunkCandidate] = []
        for folder in folders {
            worktrees.append(await inspector.candidate(for: folder))
        }
        return (caches + worktrees, nil)
    }
}
