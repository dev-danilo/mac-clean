public struct CleanupResult: Equatable, Sendable {
    public let report: RemovalReport
    public let trashedBytes: UInt64
    public let deletedBytes: UInt64
    public let milestones: [SpaceMilestone]
}
