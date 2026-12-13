public struct WalkProgress: Equatable, Sendable {
    public let items: Int
    public let allocatedBytes: UInt64
    public let directories: Int
    public let isFinal: Bool
}
