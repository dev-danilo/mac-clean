import Foundation
import SystemTools

struct WorktreeRemover: Sendable {
    private let policy: RemovalPolicy
    private let locateTools: @Sendable () async -> DeveloperTools
    private let runner: any ToolRunning

    init(policy: RemovalPolicy, runner: any ToolRunning = ToolRunner(), locateTools: @escaping @Sendable () async -> DeveloperTools) {
        self.policy = policy
        self.runner = runner
        self.locateTools = locateTools
    }

    func remove(_ request: RemovalRequest, commonDirectory: URL) async -> RemovalOutcome {
        guard !Task.isCancelled else { return .cancelled }
        let location: URL
        switch policy.verdict(for: request.url) {
        case .refused(let reason):
            return .refused(reason)
        case .allowed(let allowed):
            location = allowed
        }
        guard
            (try? location.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == false,
            let link = GitWorktreeLink(worktree: location),
            link.commonDirectory.plainPath == Self.resolved(commonDirectory),
            !link.hasRiskyConfiguration
        else { return .changedSinceScan }
        guard let git = await locateTools().git else { return .missingDeveloperTools }
        let invocation = GitCommand.invocation(
            git, ["--git-dir=\(link.commonDirectory.plainPath)", "worktree", "remove", link.worktree.plainPath], timeout: .seconds(120)
        )
        do {
            return RemovalOutcome(try await runner.run(invocation))
        } catch {
            return RemovalOutcome(toolError: error)
        }
    }

    private static func resolved(_ url: URL) -> String {
        guard let real = realpath(url.path(percentEncoded: false), nil) else { return url.plainPath }
        defer { free(real) }
        return String(cString: real)
    }
}
