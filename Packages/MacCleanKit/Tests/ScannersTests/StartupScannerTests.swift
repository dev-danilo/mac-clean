import Foundation
import SystemTools
import Testing
@testable import Scanners

@Suite("Startup scanner")
struct StartupScannerTests {
    let root = FileManager.default.temporaryDirectory.appending(path: "Startup-\(UUID().uuidString)", directoryHint: .isDirectory)

    private var locations: StartupLocations {
        StartupLocations(
            home: root.appending(path: "home"),
            localLibrary: root.appending(path: "Library"),
            userStorage: root.appending(path: "user"),
            systemStorage: root.appending(path: "system")
        )
    }

    private func write(_ values: [String: Any], to folder: URL, name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: values, format: .xml, options: 0)
        try data.write(to: folder.appending(path: "\(name).plist"))
    }

    @Test("Lists user, system and parked items, marking orphans and leaving Apple out")
    func scans() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try write(["Label": "com.example.alive", "Program": "/bin/ls"], to: locations.folder(.userAgents), name: "com.example.alive")
        try write(
            ["Label": "com.example.gone", "ProgramArguments": ["/Applications/Gone.app/Contents/MacOS/helper"]],
            to: locations.folder(.localDaemons), name: "com.example.gone"
        )
        try write(["Label": "com.apple.thing", "Program": "/bin/ls"], to: locations.folder(.localAgents), name: "com.apple.thing")
        try write(["Label": "com.example.off"], to: locations.parkingFolder(.userAgents, wasLoaded: true), name: "com.example.off")
        try write(["Label": "com.example.hidden"], to: locations.folder(.userAgents), name: "com.example.hidden")

        let entries = StartupScanner(locations: locations, isVisible: { !$0.lastPathComponent.contains("hidden") }).scan(installed: [])

        #expect(entries.map(\.name) == ["com.example.alive", "com.example.gone", "com.example.off"])
        #expect(entries.map(\.isOrphan) == [false, true, false])
        #expect(entries.map(\.isEnabled) == [true, true, false])
        #expect(entries.map(\.ownerName) == [nil, "Gone", nil])
        #expect(entries.last?.wasLoaded == true)
    }

    @Test("The owner is found by the bundle identifier")
    func owner() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try write(["Label": "com.example.app.agent", "Program": "/bin/ls"], to: locations.folder(.userAgents), name: "com.example.app.agent")
        let app = InstalledApp(url: URL(filePath: "/Applications/Example.app"), bundleIdentifier: "com.example.app", name: "Example", version: nil)
        #expect(StartupScanner(locations: locations).scan(installed: [app]).first?.ownerName == "Example")
    }
}
