import SystemTools
import Foundation
import Testing
@testable import Scanners

@Suite("System Junk: git worktrees", .enabled(if: GitFixture.isAvailable))
struct WorktreeTests {
    let sandbox: ScanSandbox
    let repository: GitFixture
    let tools = DeveloperTools(git: GitFixture.git, simctl: nil)
    let later = Date.now.addingTimeInterval(2 * 86_400)

    init() throws {
        sandbox = try ScanSandbox()
        repository = try GitFixture(at: sandbox.home("Developer/app"))
        let configuration = ["projects": [repository.repository.path(percentEncoded: false): [String: String]()]]
        try JSONSerialization.data(withJSONObject: configuration).write(to: sandbox.home(".claude.json"))
    }

    private func worktrees(now: Date? = nil, processes: ProcessSnapshot = .empty) async throws -> [JunkItem] {
        let context = try sandbox.context(processes: processes, tools: tools, now: now ?? later)
        return await sandbox.scan(.aiTools, in: context).items.filter {
            if case .worktree = $0.detail { true } else { false }
        }
    }

    @Test("A clean, unlocked, idle worktree already in the default branch is offered, unchecked")
    func eligibleWorktree() async throws {
        let folder = try repository.addWorktree(named: "idle")

        let items = try await worktrees()

        let item = try #require(items.first)
        #expect(items.count == 1)
        #expect(item.url.lastPathComponent == "idle")
        #expect(item.holds.isEmpty)
        #expect(item.isChecked == false)
        #expect(item.detail == .worktree(repository: "app", branch: "idle"))
        guard case .gitWorktree(let commonDirectory) = item.removal else {
            Issue.record("Expected a git worktree removal")
            return
        }
        #expect(commonDirectory.path(percentEncoded: false) == repository.repository.appending(path: ".git").path(percentEncoded: false))
        #expect(sandbox.exists(folder))
    }

    @Test("Retained worktrees show why", arguments: [
        WorktreeHold.uncommittedChanges, .offDefaultBranch, .locked, .inUse, .recentlyUsed, .hasSubmodules, .unverifiable
    ])
    func retained(_ hold: WorktreeHold) async throws {
        let folder = try repository.addWorktree(named: "kept")
        var now = later
        var processes = ProcessSnapshot.empty
        var sleeper: Process?
        switch hold {
        case .uncommittedChanges:
            try Data("draft".utf8).write(to: folder.appending(path: "draft.txt"))
        case .offDefaultBranch:
            try repository.commit(in: folder, file: "feature.txt")
        case .locked:
            try repository.run(["worktree", "lock", folder.path(percentEncoded: false)])
        case .inUse:
            let process = Process()
            process.executableURL = URL(filePath: "/bin/sleep")
            process.arguments = ["30"]
            process.currentDirectoryURL = folder
            try process.run()
            sleeper = process
            processes = ProcessSnapshot.capture()
        case .recentlyUsed:
            now = .now
        case .hasSubmodules:
            try Data("[submodule \"x\"]\n".utf8).write(to: folder.appending(path: ".gitmodules"))
        case .unverifiable:
            try FileManager.default.removeItem(at: repository.repository.appending(path: ".git/worktrees/kept"))
        }
        defer { sleeper?.terminate() }

        let item = try #require(try await worktrees(now: now, processes: processes).first)

        #expect(item.holds.contains(hold))
        #expect(item.isLocked)
        #expect(item.isChecked == false)
    }

    @Test("Without the Command Line Tools no worktree is offered, the app warns, and git never runs")
    func missingTools() async throws {
        try repository.addWorktree(named: "idle")
        let runner = RecordingToolRunner()
        let context = try sandbox.context(tools: DeveloperTools(git: nil, simctl: nil), runner: runner, now: later)

        let result = await sandbox.scan(.aiTools, in: context)

        #expect(result.notice == .needsCommandLineTools)
        #expect(result.items.isEmpty)
        #expect(runner.calls.isEmpty)
    }

    @Test("A repository whose config runs commands is retained as unverifiable, and git never runs the command")
    func riskyConfiguration() async throws {
        try repository.addWorktree(named: "risky")
        let marker = sandbox.url("ran")
        let config = repository.repository.appending(path: ".git/config")
        let text = try String(contentsOf: config, encoding: .utf8) + "[filter \"x\"]\n\tclean = touch \(marker.path(percentEncoded: false))\n"
        try Data(text.utf8).write(to: config)
        try Data("* filter=x\n".utf8).write(to: repository.repository.appending(path: ".claude/worktrees/risky/.gitattributes"))

        let item = try #require(try await worktrees().first)

        #expect(item.holds == [.unverifiable])
        #expect(!sandbox.exists(marker))
    }

    @Test("Worktrees of Cursor and Codex are found in their folders")
    func toolFolders() async throws {
        let cursor = sandbox.home(".cursor/worktrees/app/feature")
        try repository.run(["worktree", "add", "--quiet", "-b", "cursor-feature", cursor.path(percentEncoded: false)])
        try FileManager.default.removeItem(at: sandbox.home(".claude.json"))

        let items = try await worktrees()

        #expect(items.map(\.url.lastPathComponent) == ["feature"])
    }
}
