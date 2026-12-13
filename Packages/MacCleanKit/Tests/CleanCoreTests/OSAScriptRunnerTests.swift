import Foundation
import Testing
@testable import CleanCore

@Suite("osascript runner")
struct OSAScriptRunnerTests {
    @Test("Returns what the script returns")
    func returnsOutput() async throws {
        let output = try await OSAScriptRunner().run(#"return "0" & tab & "0" & linefeed & "1" & tab & "-128" & tab & "User canceled." & linefeed"#)
        #expect(output == "0\t0\n1\t-128\tUser canceled.\n")
    }

    @Test("Turns error -128 into a cancellation")
    func cancellation() async {
        await #expect(throws: AppleScriptError.cancelled) {
            try await OSAScriptRunner().run("error \"User canceled.\" number -128")
        }
    }

    @Test("Reports other errors with their message")
    func failure() async {
        await #expect(throws: AppleScriptError.self) {
            try await OSAScriptRunner().run("error \"boom\" number 42")
        }
    }

    @Test("The generated shell really moves an oddly named file and reports it")
    func generatedShellRuns() async throws {
        let sandbox = try Sandbox()
        let item = try sandbox.makeFile(sandbox.url(#"Library/it's "odd"; echo hacked $(id).plist"#))
        let recorder = FakeScriptRunner(output: "")
        let runner = PrivilegedRunner(policy: try sandbox.policy(), userTrash: sandbox.userTrash, scriptRunner: recorder)
        _ = try await runner.run([.moveToTrash(item)], prompt: "")
        let source = try #require(recorder.receivedSources.first)
            .replacing(" with administrator privileges", with: "")

        let output = try await OSAScriptRunner().run(source)

        #expect(output == "0\t0\t\n")
        #expect(!sandbox.exists(item))
        #expect(sandbox.exists(sandbox.userTrash.appending(path: item.lastPathComponent)))
    }
}
