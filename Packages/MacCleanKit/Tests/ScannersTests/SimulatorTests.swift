import Foundation
import SystemTools
import Testing
@testable import Scanners

@Suite("System Junk: unavailable simulators")
struct SimulatorTests {
    let sandbox: ScanSandbox
    let xcode = DeveloperTools(git: nil, simctl: URL(filePath: "/Applications/Xcode.app/Contents/Developer/usr/bin/simctl"))
    let listCommand = "simctl list --json devices unavailable"

    init() throws {
        sandbox = try ScanSandbox()
    }

    private static func listing(_ devices: [(String, Bool)]) -> String {
        let entries = devices.map { "{\"udid\": \"\($0.0)\", \"isAvailable\": \($0.1), \"name\": \"iPhone 15\"}" }
        return "{\"devices\": {\"com.apple.CoreSimulator.SimRuntime.iOS-17-0\": [\(entries.joined(separator: ","))]}}"
    }

    @Test("Each unavailable simulator is an item, checked, with its folder size, name and runtime")
    func unavailableSimulators() async throws {
        let first = "11111111-1111-1111-1111-111111111111"
        let second = "22222222-2222-2222-2222-222222222222"
        let available = "33333333-3333-3333-3333-333333333333"
        for identifier in [first, second, available] {
            try sandbox.file("Library/Developer/CoreSimulator/Devices/\(identifier)/data/disk.img", size: 30_000)
        }
        let runner = RecordingToolRunner(responses: [
            listCommand: ToolOutput(status: 0, standardOutput: Self.listing([(first, false), (second, false), (available, true)]), standardError: "")
        ])

        let result = await sandbox.scan(.unavailableSimulators, in: try sandbox.context(tools: xcode, runner: runner))

        #expect(result.names == [first, second])
        #expect(result.items.allSatisfy { $0.isChecked && $0.removal == .unavailableSimulator })
        #expect(result.items.first?.detail == .simulator(name: "iPhone 15", runtime: "iOS 17.0"))
        #expect((result.items.first?.size ?? 0) >= 30_000)
    }

    @Test("Without simctl the category doesn't show up")
    func noSimctl() async throws {
        let runner = RecordingToolRunner()
        let result = await sandbox.scan(.unavailableSimulators, in: try sandbox.context(runner: runner))
        #expect(result.items.isEmpty)
        #expect(runner.calls.isEmpty)
    }

    @Test("Device identifiers that are not UUIDs are ignored")
    func strangeIdentifiers() {
        let json = Data(Self.listing([("../../Documents", false), ("AAAA-1", false)]).utf8)
        #expect(SimulatorList.unavailableDevices(in: json).map(\.identifier) == ["AAAA-1"])
    }
}
