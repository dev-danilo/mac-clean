import Foundation
import SystemTools

struct WorktreeInspector: Sendable {
    private static let idleInterval: TimeInterval = 86_400

    let git: URL
    let runner: any ToolRunning
    let processes: ProcessSnapshot
    let now: Date

    func candidate(for worktree: URL) async -> JunkCandidate {
        guard let link = GitWorktreeLink(worktree: worktree) else {
            return Self.unverifiable(worktree, repository: worktree.lastPathComponent)
        }
        let repository = Self.repositoryName(of: link.commonDirectory)
        guard !link.hasRiskyConfiguration else {
            return Self.unverifiable(worktree, repository: repository)
        }
        var candidate = JunkCandidate(
            url: worktree,
            isChecked: false,
            detail: .worktree(repository: repository, branch: await branch(of: worktree))
        )
        candidate.removal = .gitWorktree(commonDirectory: link.commonDirectory)
        candidate.holds = await holds(of: worktree, gitDirectory: link.gitDirectory)
        return candidate
    }

    private static func unverifiable(_ worktree: URL, repository: String) -> JunkCandidate {
        var candidate = JunkCandidate(url: worktree, isChecked: false, detail: .worktree(repository: repository, branch: nil))
        candidate.holds = [.unverifiable]
        return candidate
    }

    private func holds(of worktree: URL, gitDirectory: URL) async -> [WorktreeHold] {
        var holds: [WorktreeHold] = []
        switch await hasChanges(worktree) {
        case true?: holds.append(.uncommittedChanges)
        case false?: break
        case nil: holds.append(.unverifiable)
        }
        switch await isOnDefaultBranch(worktree) {
        case false?: holds.append(.offDefaultBranch)
        case true?: break
        case nil: holds.append(.unverifiable)
        }
        if FolderListing.exists(gitDirectory.appending(path: "locked")) {
            holds.append(.locked)
        }
        if processes.hasProcess(inside: worktree) {
            holds.append(.inUse)
        }
        if isRecentlyUsed(worktree, gitDirectory: gitDirectory) {
            holds.append(.recentlyUsed)
        }
        if FolderListing.exists(worktree.appending(path: ".gitmodules")) {
            holds.append(.hasSubmodules)
        }
        return WorktreeHold.allCases.filter(holds.contains)
    }

    private func branch(of worktree: URL) async -> String? {
        guard let output = await git(worktree, ["symbolic-ref", "--quiet", "--short", "HEAD"]), output.succeeded else { return nil }
        let name = output.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    private func hasChanges(_ worktree: URL) async -> Bool? {
        guard let output = await git(worktree, ["status", "--porcelain=v1", "--untracked-files=normal"]), output.succeeded else {
            return nil
        }
        return !output.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func isOnDefaultBranch(_ worktree: URL) async -> Bool? {
        var references = ["refs/heads/main", "refs/heads/master"]
        if let output = await git(worktree, ["symbolic-ref", "--quiet", "refs/remotes/origin/HEAD"]), output.succeeded {
            let remote = output.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = remote.split(separator: "/").dropFirst(3).joined(separator: "/")
            references = name.isEmpty ? [remote] : [remote, "refs/heads/" + name]
        }
        var checkedAny = false
        for reference in references {
            guard let output = await git(worktree, ["merge-base", "--is-ancestor", "HEAD", reference]) else { return nil }
            switch output.status {
            case 0: return true
            case 1: checkedAny = true
            default: continue
            }
        }
        return checkedAny ? false : nil
    }

    private func isRecentlyUsed(_ worktree: URL, gitDirectory: URL) -> Bool {
        let gitDates = ["HEAD", "index", "logs/HEAD"].compactMap { FolderListing.modificationDate(of: gitDirectory.appending(path: $0)) }
        let ownDates = FolderListing.items(in: worktree).compactMap(\.modified)
        guard let latest = (gitDates + ownDates + [FolderListing.modificationDate(of: worktree)].compactMap { $0 }).max() else {
            return true
        }
        return now.timeIntervalSince(latest) < Self.idleInterval
    }

    private func git(_ worktree: URL, _ arguments: [String]) async -> ToolOutput? {
        try? await runner.run(GitCommand.invocation(git, ["-C", worktree.path(percentEncoded: false)] + arguments))
    }

    private static func repositoryName(of commonDirectory: URL) -> String {
        let folder = commonDirectory.lastPathComponent == ".git" ? commonDirectory.deletingLastPathComponent() : commonDirectory
        return folder.lastPathComponent
    }
}
