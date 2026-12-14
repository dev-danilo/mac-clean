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
    func failure() async throws {
        let error = await #expect(throws: AppleScriptError.self) {
            try await OSAScriptRunner().run("error \"boom\" number 42")
        }
        guard case .failed(let message) = try #require(error) else {
            Issue.record("Expected a failure, got \(String(describing: error))")
            return
        }
        #expect(message.contains("boom"))
    }

    @Test("Cancelling the task stops the script")
    func cancellingStops() async throws {
        let clock = ContinuousClock()
        let started = clock.now
        let task = Task { try await OSAScriptRunner().run("delay 30") }
        try await Task.sleep(for: .milliseconds(300))
        task.cancel()
        await #expect(throws: AppleScriptError.cancelled) {
            try await task.value
        }
        #expect(clock.now - started < .seconds(10))
    }

    @Test("Flattens Finder error messages to one line, so a file name cannot fake another result")
    func flattensMessages() async throws {
        let source = FinderTrash.singleLineHandler + "\nreturn singleLine(\"bad\" & linefeed & \"0\" & tab & \"0\" & return & \"x\")"
        #expect(try await OSAScriptRunner().run(source) == "bad 0 0 x")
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
        #expect(sandbox.exists(item) == false)
        #expect(sandbox.exists(sandbox.userTrash.appending(path: item.lastPathComponent)))
    }

    @Test("The generated shell never follows a Trash that was swapped for a link")
    func swappedTrashIsRefused() async throws {
        let sandbox = try Sandbox()
        let item = try sandbox.makeFile(sandbox.url("Library/Agents/agent.plist"))
        let elsewhere = try sandbox.makeFolder(sandbox.url("Elsewhere"))
        let recorder = FakeScriptRunner(output: "")
        let runner = PrivilegedRunner(policy: try sandbox.policy(), userTrash: sandbox.userTrash, scriptRunner: recorder)
        _ = try await runner.run([.moveToTrash(item)], prompt: "")
        let source = try #require(recorder.receivedSources.first)
            .replacing(" with administrator privileges", with: "")

        try FileManager.default.removeItem(at: sandbox.userTrash)
        try sandbox.makeSymlink(sandbox.userTrash, to: elsewhere)
        let output = try await OSAScriptRunner().run(source)
        let stage = try #require(output.firstRange(of: "Left in ").map { String(output[$0.upperBound...]).trimmingCharacters(in: .newlines) })
        defer { try? FileManager.default.removeItem(atPath: stage) }

        #expect(output.hasPrefix("0\t0") == false)
        #expect(try FileManager.default.contentsOfDirectory(atPath: elsewhere.path(percentEncoded: false)).isEmpty)
        #expect(FileManager.default.fileExists(atPath: stage + "/item"))
    }

    @Test("The generated shell refuses to move when a parent folder was swapped for a link")
    func swappedParentIsRefused() async throws {
        let sandbox = try Sandbox()
        let item = try sandbox.makeFile(sandbox.url("Library/Agents/agent.plist"))
        let decoy = try sandbox.makeFile(sandbox.url("Decoy/agent.plist"))
        let recorder = FakeScriptRunner(output: "")
        let runner = PrivilegedRunner(policy: try sandbox.policy(), userTrash: sandbox.userTrash, scriptRunner: recorder)
        _ = try await runner.run([.moveToTrash(item)], prompt: "")
        let source = try #require(recorder.receivedSources.first)
            .replacing(" with administrator privileges", with: "")

        try FileManager.default.moveItem(at: sandbox.url("Library/Agents"), to: sandbox.url("Library/Agents-moved"))
        try sandbox.makeSymlink(sandbox.url("Library/Agents"), to: sandbox.url("Decoy"))
        let output = try await OSAScriptRunner().run(source)

        #expect(output.hasPrefix("0\t0") == false)
        #expect(sandbox.exists(decoy))
        #expect(sandbox.exists(sandbox.url("Library/Agents-moved/agent.plist")))
    }
}
