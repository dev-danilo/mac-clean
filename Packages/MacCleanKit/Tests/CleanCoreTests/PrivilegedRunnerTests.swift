import Foundation
import Testing
@testable import CleanCore

@Suite("Privileged runner")
struct PrivilegedRunnerTests {
    let sandbox: Sandbox

    init() throws {
        sandbox = try Sandbox()
    }

    private func runner(_ scriptRunner: FakeScriptRunner) throws -> PrivilegedRunner {
        PrivilegedRunner(policy: try sandbox.policy(), userTrash: sandbox.userTrash, scriptRunner: scriptRunner)
    }

    @Test("Asks for the password once for the whole round")
    func onePromptPerRound() async throws {
        let scriptRunner = FakeScriptRunner(output: "0\t0\t\n1\t0\t")
        let results = try await runner(scriptRunner).run(
            [.moveToTrash(sandbox.url("Library/One.plist")), .moveToTrash(sandbox.url("Library/Two.plist"))], prompt: "Prompt"
        )
        #expect(scriptRunner.receivedSources.count == 1)
        let source = try #require(scriptRunner.receivedSources.first)
        #expect(source.hasPrefix("do shell script \""))
        #expect(source.contains("with prompt \"Prompt\" with administrator privileges without altering line endings"))
        #expect(source.contains("./'One.plist'"))
        #expect(source.contains("./'Two.plist'"))
        #expect(results.map(\.outcome) == [.succeeded, .succeeded])
    }

    @Test("Reports each task on its own")
    func reportsEachTask() async throws {
        let scriptRunner = FakeScriptRunner(output: "0\t0\t\n1\t1\tmv: rename failed\n")
        let results = try await runner(scriptRunner).run(
            ["A", "B", "C"].map { .moveToTrash(sandbox.url("Library/\($0).plist")) }, prompt: ""
        )
        #expect(results.map(\.outcome) == [.succeeded, .failed(status: 1, message: "mv: rename failed"), .notReported])
    }

    @Test("A cancelled password dialog cancels the round")
    func cancelled() async throws {
        await #expect(throws: AppleScriptError.cancelled) {
            try await runner(FakeScriptRunner(error: .cancelled)).run([.moveToTrash(sandbox.url("Library/A.plist"))], prompt: "")
        }
    }

    @Test("Pins the folder before moving, so a swapped parent cannot redirect the move")
    func pinsFolder() async throws {
        let scriptRunner = FakeScriptRunner(output: "0\t0\t")
        _ = try await runner(scriptRunner).run([.moveToTrash(sandbox.url("Library/LaunchAgents/a.plist"))], prompt: "")
        let source = try #require(scriptRunner.receivedSources.first)
        let folder = sandbox.url("Library/LaunchAgents").path(percentEncoded: false)
        #expect(source.contains(#"cd -P -- '\#(folder)' && [ \"$(/bin/pwd -P)\" = '\#(folder)' ]"#))
        #expect(source.contains(#"/bin/mv -n -- ./'a.plist' \"$stage/item\""#))
    }

    @Test("Moves through a folder only root can reach and into the pinned Trash, never through its path")
    func pinsTrash() async throws {
        let scriptRunner = FakeScriptRunner(output: "0\t0\t")
        _ = try await runner(scriptRunner).run([.moveToTrash(sandbox.url("Library/LaunchAgents/a.plist"))], prompt: "")
        let source = try #require(scriptRunner.receivedSources.first)
        let trash = try #require(NormalizedPath(resolving: sandbox.userTrash)).path
        #expect(source.contains("stage=$(/usr/bin/mktemp -d /private/var/tmp/macclean.XXXXXX)"))
        #expect(source.contains(#"cd -P -- '\#(trash)' && [ \"$(/bin/pwd -P)\" = '\#(trash)' ]"#))
        #expect(source.contains(#"/bin/mv -h -n -- \"$stage/item\" ./'a.plist'"#))
    }

    @Test("Guarded paths never reach the script and need no password")
    func guardedPaths() async throws {
        let scriptRunner = FakeScriptRunner(output: "")
        let results = try await runner(scriptRunner).run([.moveToTrash(URL(filePath: "/System/Library/Kernels"))], prompt: "")
        #expect(results.map(\.outcome) == [.refused(.system)])
        #expect(scriptRunner.receivedSources.isEmpty)
    }

    @Test("Quotes paths so their text can never become a command")
    func quotesPaths() async throws {
        let item = sandbox.url("Library/it's \"odd\"; rm -rf ~.plist")
        let scriptRunner = FakeScriptRunner(output: "0\t0\t")
        _ = try await runner(scriptRunner).run([.moveToTrash(item)], prompt: "")
        let source = try #require(scriptRunner.receivedSources.first)
        #expect(source.contains(#"/bin/mv -n -- ./'it'\\''s \"odd\"; rm -rf ~.plist'"#))
    }

    @Test("Picks a free name in the Trash")
    func uniqueTrashNames() async throws {
        try sandbox.makeFile(sandbox.userTrash.appending(path: "helper.plist"))
        let first = sandbox.url("A/helper.plist")
        let second = sandbox.url("B/helper.plist")
        let scriptRunner = FakeScriptRunner(output: "0\t0\t\n1\t0\t")
        _ = try await runner(scriptRunner).run([.moveToTrash(first), .moveToTrash(second)], prompt: "")
        let source = try #require(scriptRunner.receivedSources.first)
        #expect(source.contains("./'helper 2.plist'"))
        #expect(source.contains("./'helper 3.plist'"))
    }
}
