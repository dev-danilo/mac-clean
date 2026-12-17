public enum SpaceMilestone: UInt64, CaseIterable, Comparable, Sendable {
    case tenGigabytes = 10_000_000_000
    case fiftyGigabytes = 50_000_000_000
    case oneHundredGigabytes = 100_000_000_000
    case fiveHundredGigabytes = 500_000_000_000
    case oneTerabyte = 1_000_000_000_000

    public var bytes: UInt64 {
        rawValue
    }

    public static func < (lhs: SpaceMilestone, rhs: SpaceMilestone) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public static func next(after total: UInt64) -> SpaceMilestone? {
        allCases.first { total < $0.bytes }
    }

    public static func reached(by total: UInt64) -> SpaceMilestone? {
        allCases.last { $0.bytes <= total }
    }

    static func crossed(from previous: UInt64, to current: UInt64) -> [SpaceMilestone] {
        allCases.filter { previous < $0.bytes && $0.bytes <= current }
    }
}
