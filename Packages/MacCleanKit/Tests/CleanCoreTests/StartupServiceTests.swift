import Darwin
import Foundation
import SystemTools
import Testing
@testable import CleanCore

@Suite("Startup items")
struct StartupServiceTests {
    let sandbox: Sandbox
    let locations: StartupLocations

    init() throws {
        sandbox = try Sandbox()
        locations = StartupLocations(
            home: sandbox.home,
            localLibrary: sandbox.home("Local/Library"),
            userStorage: sandbox.home("Parked/User"),
            systemStorage: sandbox.home("Parked/System"),
            userID: 501,
            systemOwner: getuid()
        )
    }

    private func service(_ runner: FakeToolRunner, scripts: FakeScriptRunner = FakeScriptRunner(output: "0\t0\t")) throws -> StartupService {
        let policy = try sandbox.policy()
        return StartupService(
            policy: policy,
            locations: locations,
            runner: runner,
            administrator: PrivilegedRunner(policy: policy, userTrash: sandbox.userTrash, startup: locations, scriptRunner: scripts),
            trash: TrashService(policy: policy, remover: FakeRemover(trash: sandbox.url("FakeTrash")))
        )
    }

    private func agent(_ folder: StartupFolder = .userAgents) throws -> StartupTarget {
        let plist = try sandbox.makeFile(locations.folder(folder).appending(path: "com.example.agent.plist"))
        return StartupTarget(plist: plist, label: "com.example.agent", folder: folder)
    }

    private func parked(_ target: StartupTarget, wasLoaded: Bool) -> StartupTarget {
        StartupTarget(
            plist: locations.parkingFolder(target.folder, wasLoaded: wasLoaded).appending(path: target.plist.lastPathComponent),
            label: target.label,
            folder: target.folder,
            wasLoaded: wasLoaded
        )
    }

    private var agentPath: String {
        locations.folder(.userAgents).appending(path: "com.example.agent.plist").path(percentEncoded: false)
    }

    private func printed(_ path: String) -> ToolOutput {
        FakeToolRunner.succeeded("gui/501/com.example.agent = {\n\tpath = \(path)\n}")
    }

    private var loadedRunner: FakeToolRunner {
        FakeToolRunner(responses: [
            "launchctl print gui/501/com.example.agent": printed(agentPath),
            "launchctl bootout gui/501/com.example.agent": FakeToolRunner.succeeded(),
            "launchctl bootstrap gui/501 \(agentPath)": FakeToolRunner.succeeded()
        ])
    }

    @Test("Turning a loaded agent off and on again restores the same file and loads it")
    func roundTrip() async throws {
        let target = try agent()
        let path = target.plist.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)
        let before = try Data(contentsOf: target.plist)
        let runner = loadedRunner
        let service = try service(runner)

        try await service.disable(target, prompt: "")
        #expect(!sandbox.exists(target.plist))
        #expect(sandbox.exists(parked(target, wasLoaded: true).plist))

        try await service.enable(parked(target, wasLoaded: true), prompt: "")
        #expect(try Data(contentsOf: target.plist) == before)
        #expect(try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int == 0o600)
        #expect(runner.calls.last == "launchctl bootstrap gui/501 \(path)")
    }

    @Test("An agent that was not loaded is not loaded when turned on again")
    func idleStaysIdle() async throws {
        let target = try agent()
        let runner = FakeToolRunner()
        let service = try service(runner)
        try await service.disable(target, prompt: "")
        try await service.enable(parked(target, wasLoaded: false), prompt: "")
        #expect(sandbox.exists(target.plist))
        #expect(runner.calls == ["launchctl print gui/501/com.example.agent"])
    }

    @Test("A failed unload leaves the file where it was")
    func failedBootout() async throws {
        let target = try agent()
        let runner = FakeToolRunner(responses: ["launchctl print gui/501/com.example.agent": printed(agentPath)])
        await #expect(throws: StartupError.self) { try await service(runner).disable(target, prompt: "") }
        #expect(sandbox.exists(target.plist))
    }

    @Test("A service loaded from another file with the same label is left alone")
    func sameLabelElsewhere() async throws {
        let target = try agent()
        let runner = FakeToolRunner(responses: ["launchctl print gui/501/com.example.agent": printed("/Library/LaunchAgents/other.plist")])
        try await service(runner).disable(target, prompt: "")
        #expect(runner.calls == ["launchctl print gui/501/com.example.agent"])
        #expect(sandbox.exists(parked(target, wasLoaded: false).plist))
    }

    @Test("A failed load parks the file again, so it can be retried")
    func failedBootstrap() async throws {
        let target = try agent()
        try await service(loadedRunner).disable(target, prompt: "")
        await #expect(throws: StartupError.self) {
            try await service(FakeToolRunner()).enable(parked(target, wasLoaded: true), prompt: "")
        }
        #expect(!sandbox.exists(target.plist))
        #expect(sandbox.exists(parked(target, wasLoaded: true).plist))
    }

    @Test("Turning on is refused when a file is already there")
    func occupied() async throws {
        let target = try agent()
        let service = try service(FakeToolRunner())
        try await service.disable(target, prompt: "")
        try sandbox.makeFile(target.plist, size: 4)
        await #expect(throws: StartupError.occupied) {
            try await service.enable(parked(target, wasLoaded: false), prompt: "")
        }
        #expect(try Data(contentsOf: target.plist).count == 4)
    }

    @Test("Only a plist directly inside its startup folder is accepted")
    func outsideTheFolder() async throws {
        let stray = try sandbox.makeFile(sandbox.home("Documents/com.example.agent.plist"))
        let target = StartupTarget(plist: stray, label: "com.example.agent", folder: .userAgents)
        await #expect(throws: StartupError.invalidItem) { try await service(FakeToolRunner()).disable(target, prompt: "") }
        await #expect(throws: StartupError.invalidItem) { try await service(FakeToolRunner()).enable(target, prompt: "") }
    }

    @Test("An orphan agent goes to the Trash")
    func orphanToTrash() async throws {
        let target = try agent()
        try await service(loadedRunner).moveToTrash(target, prompt: "")
        #expect(!sandbox.exists(target.plist))
    }

    @Test("A system item asks for the password once")
    func systemItem() async throws {
        let target = try agent(.localDaemons)
        let scripts = FakeScriptRunner(output: "0\t0\t")
        try await service(FakeToolRunner(), scripts: scripts).disable(target, prompt: "")
        #expect(scripts.receivedSources.count == 1)
        #expect(sandbox.exists(target.plist))
    }

    @Test("A cancelled password dialog is reported as cancelled")
    func cancelled() async throws {
        let target = try agent(.localDaemons)
        await #expect(throws: StartupError.cancelled) {
            try await service(FakeToolRunner(), scripts: FakeScriptRunner(error: .cancelled)).disable(target, prompt: "")
        }
    }

    private func shell(_ command: String) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(filePath: "/bin/sh")
        process.arguments = ["-c", "umask 022; \(command)"]
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }

    @Test("The administrator script parks and restores the file")
    func scriptRoundTrip() throws {
        let target = try agent(.localDaemons)
        let script = StartupScript(locations: locations, launchctl: "/usr/bin/true")
        #expect(try shell(script.park(source: target.plist, label: target.label, folder: .localDaemons, wasLoaded: true)) == 0)
        #expect(!sandbox.exists(target.plist))
        let held = parked(target, wasLoaded: true).plist
        #expect(sandbox.exists(held))
        #expect(try shell(script.restore(parked: held, folder: .localDaemons, wasLoaded: true)) == 0)
        #expect(sandbox.exists(target.plist))
        #expect(!sandbox.exists(held))
    }

    @Test("The administrator script parks the file again when loading fails")
    func scriptFailedLoad() throws {
        let target = try agent(.localDaemons)
        let parking = StartupScript(locations: locations, launchctl: "/usr/bin/true")
        #expect(try shell(parking.park(source: target.plist, label: target.label, folder: .localDaemons, wasLoaded: true)) == 0)
        let held = parked(target, wasLoaded: true).plist
        let failing = StartupScript(locations: locations, launchctl: "/usr/bin/false")
        #expect(try shell(failing.restore(parked: held, folder: .localDaemons, wasLoaded: true)) != 0)
        #expect(sandbox.exists(held))
        #expect(!sandbox.exists(target.plist))
    }

    @Test("The administrator script refuses a storage folder others can write")
    func scriptRefusesOpenStorage() throws {
        let target = try agent(.localDaemons)
        try sandbox.makeFolder(locations.systemStorage)
        try FileManager.default.setAttributes([.posixPermissions: 0o777], ofItemAtPath: locations.systemStorage.path(percentEncoded: false))
        let script = StartupScript(locations: locations, launchctl: "/usr/bin/true")
        #expect(try shell(script.park(source: target.plist, label: target.label, folder: .localDaemons, wasLoaded: false)) != 0)
        #expect(sandbox.exists(target.plist))
    }
}
