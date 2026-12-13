public struct CleanupResult: Equatable, Sendable {
    public let report: RemovalReport
    public let milestones: [SpaceMilestone]
}
