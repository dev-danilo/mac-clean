public struct RemovalReport: Equatable, Sendable {
    public struct Entry: Equatable, Sendable {
        public let request: RemovalRequest
        public let outcome: RemovalOutcome
    }

    public let entries: [Entry]

    public var removedBytes: UInt64 {
        entries.reduce(0) { total, entry in
            entry.outcome == .removed ? total.addingReportingOverflow(entry.request.allocatedSize).partialValue : total
        }
    }

    public var removedCount: Int {
        entries.count { $0.outcome == .removed }
    }

    public var refusedCount: Int {
        entries.count { if case .refused = $0.outcome { true } else { false } }
    }

    public var failedCount: Int {
        entries.count { if case .failed = $0.outcome { true } else { false } }
    }
}
