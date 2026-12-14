extension UInt64 {
    func saturatingAdding(_ other: UInt64) -> UInt64 {
        let (sum, overflow) = addingReportingOverflow(other)
        return overflow ? .max : sum
    }
}

extension Sequence<UInt64> {
    func saturatingSum() -> UInt64 {
        reduce(0) { $0.saturatingAdding($1) }
    }
}
