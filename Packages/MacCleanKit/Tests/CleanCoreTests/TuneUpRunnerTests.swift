import Foundation
import SystemTools
import Testing
@testable import CleanCore

@Suite("Tune-up")
struct TuneUpRunnerTests {
    let sandbox: Sandbox

    init() throws {
        sandbox = try Sandbox()
    }

    private actor Log {
        var outcomes: [TuneUpTask: TuneUpOutcome] = [:]

        func record(_ task: TuneUpTask, _ outcome: TuneUpOutcome) {
            outcomes[task] = outcome
        }
    }

    private func run(
        _ tasks: [TuneUpTask],
        tools: FakeToolRunner = FakeToolRunner(),
        scripts: FakeScriptRunner = FakeScriptRunner(output: ""),
        confirmation: DeletionConfirmation? = nil,
        browserOpen: Bool = false
    ) async throws -> [TuneUpTask: TuneUpOutcome] {
        let log = Log()
        let administrator = PrivilegedRunner(policy: try sandbox.policy(), userTrash: sandbox.userTrash, scriptRunner: scripts)
        await TuneUpRunner(runner: tools, administrator: administrator).run(
            tasks, confirmation: confirmation, prompt: "", browserIsOpen: { browserOpen }, started: { _ in },
            finished: { await log.record($0, $1) }
        )
        return await log.outcomes
    }

    @Test("Tasks that need a password share one prompt and report one by one")
    func onePrompt() async throws {
        let scripts = FakeScriptRunner(output: "0\t0\t\n1\t1\tindexing failed")
        let outcomes = try await run([.dns, .spotlight], scripts: scripts)
        #expect(scripts.receivedSources.count == 1)
        #expect(outcomes == [.dns: .succeeded, .spotlight: .failed("indexing failed")])
    }

    @Test("Cancelling the password cancels every task in the round")
    func cancelled() async throws {
        let outcomes = try await run([.dns, .memory], scripts: FakeScriptRunner(error: .cancelled))
        #expect(outcomes == [.dns: .cancelled, .memory: .cancelled])
    }

    @Test("Deleting snapshots needs the hold")
    func snapshots() async throws {
        let scripts = FakeScriptRunner(output: "0\t0\t")
        #expect(try await run([.snapshots], scripts: scripts) == [.snapshots: .needsConfirmation])
        #expect(scripts.receivedSources.isEmpty)
        let confirmation = DeletionConfirmation(items: TuneUpRunner.snapshotConfirmationItems, gesture: .confirmedInAccessibleDialog)
        #expect(try await run([.snapshots], scripts: scripts, confirmation: confirmation) == [.snapshots: .succeeded])
        #expect(scripts.receivedSources.count == 1)
    }

    @Test("Rebuilding fonts is refused while a browser is open")
    func fontsWithBrowser() async throws {
        let tools = FakeToolRunner()
        #expect(try await run([.fonts], tools: tools, browserOpen: true) == [.fonts: .browserOpen])
        #expect(tools.calls.isEmpty)
    }

    @Test("A user task runs its fixed commands without a password")
    func userTask() async throws {
        let tools = FakeToolRunner(responses: [
            "qlmanage -r": FakeToolRunner.succeeded(),
            "qlmanage -r cache": FakeToolRunner.succeeded()
        ])
        #expect(try await run([.quickLook], tools: tools) == [.quickLook: .succeeded])
        #expect(tools.calls == ["qlmanage -r", "qlmanage -r cache"])
    }
}
