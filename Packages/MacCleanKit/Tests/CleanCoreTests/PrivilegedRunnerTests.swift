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
        let results = try await runner(scriptRunner).run([.flushDNSCache, .purgeInactiveMemory], prompt: "Prompt")
        #expect(scriptRunner.receivedSources.count == 1)
        let source = try #require(scriptRunner.receivedSources.first)
        #expect(source.hasPrefix("do shell script \""))
        #expect(source.contains("with prompt \"Prompt\" with administrator privileges without altering line endings"))
        #expect(source.contains("/usr/bin/dscacheutil -flushcache && /usr/bin/killall -HUP mDNSResponder"))
        #expect(source.contains("/usr/sbin/purge"))
        #expect(results.map(\.outcome) == [.succeeded, .succeeded])
    }

    @Test("Reports each task on its own")
    func reportsEachTask() async throws {
        let scriptRunner = FakeScriptRunner(output: "0\t0\t\n1\t1\tmdutil: unable to erase\n")
        let results = try await runner(scriptRunner).run([.flushDNSCache, .reindexSpotlight, .deleteLocalSnapshots], prompt: "")
        #expect(results.map(\.outcome) == [
            .succeeded, .failed(status: 1, message: "mdutil: unable to erase"), .notReported
        ])
    }

    @Test("A cancelled password dialog cancels the round")
    func cancelled() async throws {
        await #expect(throws: AppleScriptError.cancelled) {
            try await runner(FakeScriptRunner(error: .cancelled)).run([.purgeInactiveMemory], prompt: "")
        }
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
        #expect(source.contains(#"/bin/mv -- '"#))
        #expect(source.contains(#"it'\\''s \"odd\"; rm -rf ~.plist'"#))
    }

    @Test("Picks a free name in the Trash")
    func uniqueTrashNames() async throws {
        try sandbox.makeFile(sandbox.userTrash.appending(path: "helper.plist"))
        let first = sandbox.url("A/helper.plist")
        let second = sandbox.url("B/helper.plist")
        let scriptRunner = FakeScriptRunner(output: "0\t0\t\n1\t0\t")
        _ = try await runner(scriptRunner).run([.moveToTrash(first), .moveToTrash(second)], prompt: "")
        let source = try #require(scriptRunner.receivedSources.first)
        let trash = sandbox.userTrash.path(percentEncoded: false)
        #expect(source.contains("\(trash)helper 2.plist"))
        #expect(source.contains("\(trash)helper 3.plist"))
    }
}
