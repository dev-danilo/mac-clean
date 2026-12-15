public struct CPUTicks: Equatable, Sendable {
    public let busy: UInt64
    public let total: UInt64

    public init(busy: UInt64, total: UInt64) {
        self.busy = busy
        self.total = total
    }

    public func usage(since earlier: CPUTicks) -> Double? {
        guard total > earlier.total, busy >= earlier.busy else { return nil }
        let delta = Double(total - earlier.total)
        return min(1, max(0, Double(busy - earlier.busy) / delta))
    }
}
