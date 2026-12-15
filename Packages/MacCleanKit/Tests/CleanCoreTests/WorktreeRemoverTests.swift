import Foundation
import SystemTools
import Testing
@testable import CleanCore

enum TestGit {
    static let path = [
        "/Library/Developer/CommandLineTools/usr/bin/git", "/Applications/Xcode.app/Contents/Developer/usr/bin/git"
    ].first { FileManager.default.isExecutableFile(atPath: $0) }
}

@Suite("Worktree removal", .enabled(if: TestGit.path != nil))
struct WorktreeRemoverTests {

    let sandbox: Sandbox
    let repository: URL

    init() throws {
        sandbox = try Sandbox()
        repository = try sandbox.makeFolder(sandbox.home("Developer/app"))
        try git(["init", "--quiet", "-b", "main"])
        try Data("hello\n".utf8).write(to: repository.appending(path: "README.md"))
        try git(["add", "README.md"])
        try git(["commit", "--quiet", "-m", "first"])
    }

    @discardableResult
    private func git(_ arguments: [String], in folder: URL? = nil) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(filePath: try #require(TestGit.path))
        process.arguments = ["-C", (folder ?? repository).path(percentEncoded: false)] + arguments
        process.environment = [
            "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1", "GIT_AUTHOR_NAME": "T", "GIT_AUTHOR_EMAIL": "t@example.com",
            "GIT_COMMITTER_NAME": "T", "GIT_COMMITTER_EMAIL": "t@example.com"
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }

    private func remover() throws -> WorktreeRemover {
        let tools = DeveloperTools(git: URL(filePath: try #require(TestGit.path)), simctl: nil)
        return WorktreeRemover(policy: try sandbox.policy(), locateTools: { tools })
    }

    private func addWorktree(_ name: String) throws -> URL {
        let worktree = sandbox.home("Developer/app/.claude/worktrees/\(name)")
        try git(["worktree", "add", "--quiet", "-b", name, worktree.path(percentEncoded: false)])
        return worktree
    }

    @Test("Removes a clean worktree with git, without the Trash, and keeps its branch")
    func removesCleanWorktree() async throws {
        let worktree = sandbox.home("Developer/app/.claude/worktrees/done")
        try git(["worktree", "add", "--quiet", "-b", "done", worktree.path(percentEncoded: false)])
        try sandbox.makeFile(worktree.appending(path: ".env"))
        try Data(".env\n".utf8).write(to: repository.appending(path: ".git/info/exclude"))

        let outcome = try await remover().remove(
            RemovalRequest(url: worktree, allocatedSize: 1), commonDirectory: repository.appending(path: ".git")
        )

        #expect(outcome == .removed)
        #expect(!sandbox.exists(worktree))
        #expect(try git(["rev-parse", "--verify", "--quiet", "refs/heads/done"]) == 0)
        #expect(!sandbox.exists(sandbox.url("FakeTrash")))
    }

    @Test("Git refuses a worktree that changed after the scan, and it stays")
    func refusesDirtyWorktree() async throws {
        let worktree = sandbox.home("Developer/app/.claude/worktrees/dirty")
        try git(["worktree", "add", "--quiet", "-b", "dirty", worktree.path(percentEncoded: false)])
        try Data("changed\n".utf8).write(to: worktree.appending(path: "README.md"))

        let outcome = try await remover().remove(
            RemovalRequest(url: worktree, allocatedSize: 1), commonDirectory: repository.appending(path: ".git")
        )

        guard case .failed = outcome else {
            Issue.record("Expected a failure, got \(outcome)")
            return
        }
        #expect(sandbox.exists(worktree.appending(path: "README.md")))
    }

    @Test("A repository whose config runs commands is left alone, and the command never runs")
    func riskyConfiguration() async throws {
        let worktree = try addWorktree("risky")
        let marker = sandbox.url("ran")
        let config = repository.appending(path: ".git/config")
        let text = try String(contentsOf: config, encoding: .utf8) + "[filter \"x\"]\n\tclean = touch \(marker.path(percentEncoded: false))\n"
        try Data(text.utf8).write(to: config)

        let outcome = try await remover().remove(RemovalRequest(url: worktree, allocatedSize: 1), commonDirectory: repository.appending(path: ".git"))

        #expect(outcome == .changedSinceScan)
        #expect(sandbox.exists(worktree))
        #expect(!sandbox.exists(marker))
    }

    @Test("A worktree that now belongs to another repository, or a link in its place, is left alone")
    func changedLink() async throws {
        let worktree = try addWorktree("moved")
        let other = try sandbox.makeFolder(sandbox.url("other/.git"))
        let link = sandbox.home("Developer/link-to-worktree")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: worktree)

        let wrongRepository = try await remover().remove(RemovalRequest(url: worktree, allocatedSize: 1), commonDirectory: other)
        let throughLink = try await remover().remove(RemovalRequest(url: link, allocatedSize: 1), commonDirectory: repository.appending(path: ".git"))

        #expect(wrongRepository == .changedSinceScan)
        #expect(throughLink == .changedSinceScan)
        #expect(sandbox.exists(worktree.appending(path: "README.md")))
    }
}
