import Foundation
import Testing
@testable import CleanCore

@Suite("Diagnostics report")
struct DiagnosticsReportTests {
    private let report = DiagnosticsReport(
        appVersion: "1.0",
        systemVersion: OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 0),
        permissions: [.fullDiskAccess: .denied],
        entries: [
            DiagnosticsReport.Entry(channel: .systemJunk, lastScan: Date(timeIntervalSince1970: 0), freedBytes: 42),
            DiagnosticsReport.Entry(channel: .trash, lastScan: nil, freedBytes: 0)
        ]
    )

    @Test("Lists versions, permissions and scans")
    func content() {
        let text = report.text
        #expect(text.contains("MacClean 1.0"))
        #expect(text.contains("macOS 27.2.0"))
        #expect(text.contains("fullDiskAccess: denied"))
        #expect(text.contains("notifications: unknown"))
        #expect(text.contains("systemJunk: last scan 1970-01-01T00:00:00Z, freed 42 bytes"))
        #expect(text.contains("trash: last scan never"))
    }

    @Test("Carries no path")
    func noPaths() {
        #expect(!report.text.contains("/"))
        #expect(!report.text.contains(NSUserName()))
    }
}
