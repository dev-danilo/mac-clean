public struct SelectionSummary: Equatable, Sendable {
    public static let empty = SelectionSummary(bytes: 0, count: 0)

    public let bytes: UInt64
    public let count: Int

    public init(bytes: UInt64, count: Int) {
        self.bytes = bytes
        self.count = count
    }
}
