import Foundation
import Testing
@testable import CleanCore

@Suite("Space ledger")
struct SpaceLedgerTests {
    let sandbox: Sandbox
    let file: URL

    init() throws {
        sandbox = try Sandbox()
        file = sandbox.url("ledger.json")
    }

    @Test("Adds up the space per channel and in total")
    func accumulates() throws {
        let ledger = try SpaceLedger(fileURL: file)
        try ledger.record(1_000, for: .systemJunk)
        try ledger.record(500, for: .systemJunk)
        try ledger.record(250, for: .trash)
        #expect(ledger.bytes(for: .systemJunk) == 1_500)
        #expect(ledger.bytes(for: .trash) == 250)
        #expect(ledger.bytes(for: .disks) == 0)
        #expect(ledger.totalBytes == 1_750)
    }

    @Test("Keeps the totals across restarts")
    func persists() throws {
        try SpaceLedger(fileURL: file).record(42, for: .uninstaller)
        #expect(try SpaceLedger(fileURL: file).bytes(for: .uninstaller) == 42)
    }

    @Test("Reports each milestone once, when it is crossed")
    func milestones() throws {
        let ledger = try SpaceLedger(fileURL: file)
        #expect(try ledger.record(9_000_000_000, for: .systemJunk).isEmpty)
        #expect(try ledger.record(2_000_000_000, for: .trash) == [.tenGigabytes])
        #expect(try ledger.record(600_000_000_000, for: .spaceLens) == [.fiftyGigabytes, .oneHundredGigabytes, .fiveHundredGigabytes])
        #expect(try ledger.record(1, for: .spaceLens).isEmpty)
        #expect(try ledger.record(400_000_000_000, for: .duplicates) == [.oneTerabyte])
    }

    @Test("Milestones are 10, 50, 100 and 500 GB and 1 TB in decimal units")
    func milestoneValues() {
        #expect(SpaceMilestone.allCases.map(\.bytes) == [
            10_000_000_000, 50_000_000_000, 100_000_000_000, 500_000_000_000, 1_000_000_000_000
        ])
    }

    @Test("Never overflows")
    func saturates() throws {
        let ledger = try SpaceLedger(fileURL: file)
        try ledger.record(.max - 1, for: .systemJunk)
        try ledger.record(10, for: .trash)
        #expect(ledger.totalBytes == .max)
    }
}
