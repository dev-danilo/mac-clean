import Foundation
import SystemTools
import Testing
@testable import CleanCore

@MainActor
@Suite("Cleanup steps")
struct CleanupStepTests {
    static let simctl = URL(filePath: "/Applications/Xcode.app/Contents/Developer/usr/bin/simctl")
    static let device = "11111111-1111-1111-1111-111111111111"

    let sandbox: Sandbox

    init() throws {
        sandbox = try Sandbox()
    }

    private func cache(_ name: String) throws -> RemovalRequest {
        RemovalRequest(url: try sandbox.makeFile(sandbox.home("Library/Caches/com.example.app/\(name)")), allocatedSize: 1_000)
    }

    private func simulator(_ identifier: String = device) throws -> RemovalRequest {
        let folder = try sandbox.makeFolder(sandbox.home("Library/Developer/CoreSimulator/Devices/\(identifier)"))
        return RemovalRequest(url: folder, allocatedSize: 5_000)
    }

    private static func listing(_ identifiers: [String]) -> ToolOutput {
        let devices = identifiers.map { "{\"udid\": \"\($0)\", \"isAvailable\": false, \"name\": \"iPhone\"}" }.joined(separator: ",")
        return FakeToolRunner.succeeded("{\"devices\": {\"com.apple.CoreSimulator.SimRuntime.iOS-17-0\": [\(devices)]}}")
    }

    private func held(_ requests: [RemovalRequest]) -> DeletionConfirmation {
        DeletionConfirmation(items: requests.map(\.url), gesture: .held(.seconds(2)))
    }

    private func run(
        _ plan: CleanupPlan,
        with services: CleanupServices,
        confirmation: DeletionConfirmation? = nil
    ) async throws -> CleanupSession {
        let session = CleanupSession(plan: plan, services: services)
        session.start(confirmation: confirmation)
        await session.waitUntilDone()
        return session
    }

    @Test("Runs each step on its own route, in order, and splits what went to the Trash from what was deleted")
    func mixedRoutes() async throws {
        let first = try cache("a.cache")
        let device = try simulator()
        let runner = FakeToolRunner(responses: [
            "simctl list --json devices unavailable": Self.listing([Self.device]),
            "simctl delete \(Self.device)": FakeToolRunner.succeeded()
        ])
        let services = try sandbox.cleanupServices(runner: runner, tools: DeveloperTools(git: nil, simctl: Self.simctl))
        let plan = CleanupPlan(
            steps: [CleanupStep(route: .trash, requests: [first]), CleanupStep(route: .unavailableSimulators, requests: [device])],
            channel: .systemJunk
        )

        let session = try await run(plan, with: services, confirmation: held([device]))

        let result = try #require(session.finishedResult)
        #expect(result.report.entries.map(\.outcome) == [.removed, .removed])
        #expect(result.trashedBytes == 1_000)
        #expect(result.deletedBytes == 5_000)
        #expect(runner.calls.contains("simctl delete \(Self.device)"))
        #expect(services.ledger.bytes(for: .systemJunk) == 6_000)
        #expect(plan.requiresHold)
        #expect(plan.trashRequests == [first])
        #expect(plan.deletedRequests == [device])
    }

    @Test("What leaves for good without going to the Trash needs the hold confirmation, and nothing runs without it")
    func holdIsRequired() async throws {
        let first = try cache("a.cache")
        let device = try simulator()
        let runner = FakeToolRunner(responses: ["simctl list --json devices unavailable": Self.listing([Self.device])])
        let plan = CleanupPlan(
            steps: [CleanupStep(route: .trash, requests: [first]), CleanupStep(route: .unavailableSimulators, requests: [device])],
            channel: nil
        )

        let session = try await run(plan, with: try sandbox.cleanupServices(runner: runner, tools: DeveloperTools(git: nil, simctl: Self.simctl)))

        #expect(session.phase == .failed(.itemsNotConfirmed))
        #expect(runner.calls.isEmpty)
        #expect(sandbox.exists(first.url))
    }

    @Test("Only simulators that are still unavailable are deleted, one by one, each through the guard")
    func simulatorsAreChecked() async throws {
        let listed = try simulator()
        let other = try simulator("22222222-2222-2222-2222-222222222222")
        let guarded = RemovalRequest(url: sandbox.home("Library/Keychains/33333333-3333-3333-3333-333333333333"), allocatedSize: 1)
        let runner = FakeToolRunner(responses: [
            "simctl list --json devices unavailable": Self.listing([Self.device, "33333333-3333-3333-3333-333333333333"]),
            "simctl delete \(Self.device)": FakeToolRunner.succeeded()
        ])
        let requests = [listed, other, guarded]

        let session = try await run(
            CleanupPlan(steps: [CleanupStep(route: .unavailableSimulators, requests: requests)], channel: nil),
            with: try sandbox.cleanupServices(runner: runner, tools: DeveloperTools(git: nil, simctl: Self.simctl)),
            confirmation: held(requests)
        )

        let outcomes = try #require(session.finishedResult).report.entries.map(\.outcome)
        #expect(outcomes == [.removed, .changedSinceScan, .refused(.keychains)])
        #expect(runner.calls.filter { $0.hasPrefix("simctl delete") } == ["simctl delete \(Self.device)"])
    }

    @Test("Without simctl the simulators are not deleted and nothing runs")
    func simulatorsWithoutXcode() async throws {
        let runner = FakeToolRunner()
        let device = try simulator()
        let session = try await run(
            CleanupPlan(steps: [CleanupStep(route: .unavailableSimulators, requests: [device])], channel: nil),
            with: try sandbox.cleanupServices(runner: runner),
            confirmation: held([device])
        )
        #expect(try #require(session.finishedResult).report.entries.map(\.outcome) == [.missingDeveloperTools])
        #expect(runner.calls.isEmpty)
    }

    @Test("When a prerequisite step fails, the rest is skipped and left in place")
    func prerequisite() async throws {
        let app = RemovalRequest(url: try sandbox.makeFolder(sandbox.url("Applications/Tool.app")), allocatedSize: 10)
        let leftover = try cache("tool.cache")
        let plan = CleanupPlan(
            steps: [
                CleanupStep(route: .trashAsAdministrator(prompt: "MacClean"), requests: [app], isPrerequisite: true),
                CleanupStep(route: .trash, requests: [leftover])
            ],
            channel: .uninstaller
        )

        let session = try await run(plan, with: try sandbox.cleanupServices(administrator: FakeScriptRunner(error: .cancelled)))

        #expect(try #require(session.finishedResult).report.entries.map(\.outcome) == [.cancelled, .cancelled])
        #expect(sandbox.exists(leftover.url))
        #expect(!plan.requiresHold)
    }

    @Test("The administrator step reports each item from the script")
    func administratorOutcomes() async throws {
        let first = try cache("one.cache")
        let second = try cache("two.cache")
        let session = try await run(
            CleanupPlan(steps: [CleanupStep(route: .trashAsAdministrator(prompt: "MacClean"), requests: [first, second])], channel: nil),
            with: try sandbox.cleanupServices(administrator: FakeScriptRunner(output: "0\t0\t\n1\t1\tdenied"))
        )
        #expect(try #require(session.finishedResult).report.entries.map(\.outcome) == [.removed, .failed("denied")])
    }

    @Test("A script or tool stopped while it runs reports items that may have moved")
    func interrupted() async {
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return RemovalOutcome(scriptError: .cancelled)
        }
        #expect(await task.value == .interrupted)
        #expect(RemovalOutcome(scriptError: .cancelled) == .cancelled)
        #expect(RemovalOutcome(toolError: .timedOut) == .interrupted)
    }

    @Test("A guarded worktree never reaches git")
    func guardedWorktree() async throws {
        let keychains = RemovalRequest(url: try sandbox.makeFolder(sandbox.home("Library/Keychains/project")), allocatedSize: 1)
        let runner = FakeToolRunner()
        let session = try await run(
            CleanupPlan(steps: [CleanupStep(route: .gitWorktree(commonDirectory: sandbox.url("repo/.git")), requests: [keychains])], channel: nil),
            with: try sandbox.cleanupServices(runner: runner),
            confirmation: held([keychains])
        )
        #expect(try #require(session.finishedResult).report.entries.map(\.outcome) == [.refused(.keychains)])
        #expect(runner.calls.isEmpty)
    }

    @Test("The Finder script checks the item again, code point by code point, right before deleting it")
    func finderChecksAgain() async throws {
        let item = try cache("finder.cache")
        let finder = FakeScriptRunner(output: "0\t0")
        let session = try await run(
            CleanupPlan(steps: [CleanupStep(route: .trashWithFinder, requests: [item])], channel: nil),
            with: try sandbox.cleanupServices(finder: finder)
        )
        let source = try #require(finder.receivedSources.first)
        let path = item.url.plainPath
        #expect(try #require(session.finishedResult).report.entries.map(\.outcome) == [.removed])
        #expect(source.contains("set resolvedPath to id of (POSIX path of itemAlias)"))
        #expect(source.contains("if resolvedPath is not (id of \"\(path)\") and resolvedPath is not (id of \"\(path)/\") then error"))
        let check = try #require(source.range(of: "if resolvedPath is not"))
        let delete = try #require(source.range(of: "tell application \"Finder\" to delete itemAlias"))
        #expect(check.upperBound < delete.lowerBound)
    }
}
