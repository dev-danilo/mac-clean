import Foundation

public struct LargeFileFilter: Equatable, Sendable {
    public enum Age: CaseIterable, Sendable {
        case any
        case threeMonths
        case sixMonths
        case oneYear

        var months: Int {
            switch self {
            case .any: 0
            case .threeMonths: 3
            case .sixMonths: 6
            case .oneYear: 12
            }
        }
    }

    public enum Order: CaseIterable, Sendable {
        case largestFirst
        case mostForgottenFirst
        case name
    }

    public static let selectableMinimums: [UInt64] = [10, 50, 100, 500, 1_000].map { $0 * 1_000_000 }
    public static let defaultMinimum: UInt64 = 100_000_000

    public var minimumBytes: UInt64
    public var kind: FileKind?
    public var age: Age
    public var order: Order

    public init(
        minimumBytes: UInt64 = LargeFileFilter.defaultMinimum,
        kind: FileKind? = nil,
        age: Age = .any,
        order: Order = .largestFirst
    ) {
        self.minimumBytes = minimumBytes
        self.kind = kind
        self.age = age
        self.order = order
    }

    public func apply(to files: [LargeFile], now: Date = .now, calendar: Calendar = .current) -> [LargeFile] {
        let cutoff = age == .any ? nil : calendar.date(byAdding: .month, value: -age.months, to: now)
        let kept = files.filter { file in
            file.size >= minimumBytes
                && (kind == nil || file.kind == kind)
                && (cutoff.map { file.lastUsed < $0 } ?? true)
        }
        switch order {
        case .largestFirst:
            return kept.sorted { ($0.size, $1.name) > ($1.size, $0.name) }
        case .mostForgottenFirst:
            return kept.sorted { ($0.lastUsed, $0.name) < ($1.lastUsed, $1.name) }
        case .name:
            return kept.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }
}
