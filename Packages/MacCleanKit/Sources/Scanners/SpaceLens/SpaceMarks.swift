public struct SpaceMarks: Equatable, Sendable {
    private var sizes: [[String]: UInt64] = [:]

    public init() {}

    public var trails: [[String]] {
        sizes.keys.sorted { $0.lexicographicallyPrecedes($1) }
    }

    public var count: Int {
        sizes.count
    }

    public var bytes: UInt64 {
        sizes.values.reduce(0, &+)
    }

    public func size(of trail: [String]) -> UInt64? {
        sizes[trail]
    }

    public func contains(_ trail: [String]) -> Bool {
        sizes[trail] != nil
    }

    public func isInsideMarked(_ trail: [String]) -> Bool {
        (0..<trail.count).contains { sizes[Array(trail.prefix($0))] != nil }
    }

    public mutating func mark(_ trail: [String], size: UInt64) {
        guard !trail.isEmpty, !isInsideMarked(trail) else { return }
        sizes = sizes.filter { !$0.key.starts(with: trail) }
        sizes[trail] = size
    }

    public mutating func unmark(_ trail: [String]) {
        sizes[trail] = nil
    }
}
