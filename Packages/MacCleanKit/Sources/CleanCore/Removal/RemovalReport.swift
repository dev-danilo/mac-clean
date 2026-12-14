public struct RemovalReport: Equatable, Sendable {
    public struct Entry: Equatable, Sendable {
        public let request: RemovalRequest
        public let outcome: RemovalOutcome
    }

    public let entries: [Entry]

    public var removedBytes: UInt64 {
        entries.lazy.filter { $0.outcome == .removed }.map(\.request.allocatedSize).saturatingSum()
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
