import Foundation
import Testing
@testable import CleanCore

@Suite("Finder trash")
struct FinderTrashTests {
    let sandbox: Sandbox

    init() throws {
        sandbox = try Sandbox()
    }

    @Test("Sends allowed items to the Finder and reads its answer item by item")
    func readsOutcomes() async throws {
        let first = sandbox.url("Applications/One.app")
        let second = sandbox.url("Applications/Two.app")
        let third = sandbox.url("Applications/Three.app")
        let scriptRunner = FakeScriptRunner(output: "0\t0\n1\t-128\tUser canceled.\n2\t-10000\tAccess denied\n")
        let report = try await FinderTrash(policy: try sandbox.policy(), scriptRunner: scriptRunner).moveToTrash([
            RemovalRequest(url: first, allocatedSize: 10),
            RemovalRequest(url: second, allocatedSize: 20),
            RemovalRequest(url: third, allocatedSize: 30)
        ])
        #expect(report.entries.map(\.outcome) == [.removed, .cancelled, .failed("Access denied")])
        #expect(report.removedBytes == 10)
        let source = try #require(scriptRunner.receivedSources.first)
        #expect(source.contains("set itemAlias to (POSIX file \"\(first.path(percentEncoded: false))\") as alias"))
        #expect(source.contains("tell application \"Finder\" to delete itemAlias"))
    }

    @Test("Guarded items never reach the Finder")
    func guardedItems() async throws {
        let scriptRunner = FakeScriptRunner(output: "")
        let report = try await FinderTrash(policy: try sandbox.policy(), scriptRunner: scriptRunner)
            .moveToTrash([RemovalRequest(url: sandbox.home("Library/Keychains"), allocatedSize: 1)])
        #expect(report.entries.map(\.outcome) == [.refused(.keychains)])
        #expect(scriptRunner.receivedSources.isEmpty)
    }

    @Test("Never hands a link to the Finder, which would move the item it points to")
    func refusesLinks() async throws {
        let target = sandbox.url("Applications/Real.app")
        try sandbox.makeFolder(target)
        let link = try sandbox.makeSymlink(sandbox.url("Applications/Link.app"), to: target)
        let scriptRunner = FakeScriptRunner(output: "")
        let report = try await FinderTrash(policy: try sandbox.policy(), scriptRunner: scriptRunner)
            .moveToTrash([RemovalRequest(url: link, allocatedSize: 1)])
        #expect(report.entries.map(\.outcome) == [.refused(.invalidPath)])
        #expect(scriptRunner.receivedSources.isEmpty)
    }

    @Test("Escapes quotes and backslashes in paths")
    func escapesPaths() async throws {
        let item = sandbox.url(#"Applications/Say "Hi" \ Now.app"#)
        let scriptRunner = FakeScriptRunner(output: "0\t0")
        _ = try await FinderTrash(policy: try sandbox.policy(), scriptRunner: scriptRunner)
            .moveToTrash([RemovalRequest(url: item, allocatedSize: 1)])
        let source = try #require(scriptRunner.receivedSources.first)
        #expect(source.contains(#"Say \"Hi\" \\ Now.app""#))
    }
}
