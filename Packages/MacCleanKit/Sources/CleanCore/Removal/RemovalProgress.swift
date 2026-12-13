public struct RemovalProgress: Equatable, Sendable {
    public let completed: Int
    public let total: Int
    public let current: RemovalRequest

    public var fraction: Double {
        total == 0 ? 1 : Double(completed) / Double(total)
    }
}
