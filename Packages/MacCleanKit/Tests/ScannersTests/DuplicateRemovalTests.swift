import Foundation
import Testing
@testable import Scanners

@Suite("Duplicate removal")
struct DuplicateRemovalTests {
    @Test("Never removes the kept copy, and stops when a file changed after the scan")
    func changes() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "Removal-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        for name in ["a", "b"] {
            try Data(repeating: 1, count: 4_096).write(to: root.appending(path: name))
        }
        let scanned = try await DuplicateScanner(roots: [root], minimumBytes: 1).scan()
        let group = try #require(scanned.first).files
        let chosen = Set(group.map(\.url))

        let removal = DuplicateRemoval(groups: [group], chosen: chosen)
        #expect(removal.victims == [group[1].url])
        #expect(removal.changed == 0)
        #expect(!removal.stillApplies(to: group[0].url))

        try Data(repeating: 2, count: 8_192).write(to: group[0].url)
        #expect(!removal.stillApplies(to: group[1].url))
        let after = DuplicateRemoval(groups: [group], chosen: chosen)
        #expect(after.victims.isEmpty)
        #expect(after.changed == 1)
    }
}
