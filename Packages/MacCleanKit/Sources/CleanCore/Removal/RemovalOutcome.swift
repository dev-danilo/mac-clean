public enum RemovalOutcome: Equatable, Sendable {
    case removed
    case refused(GuardReason)
    case failed(String)
    case cancelled
    case interrupted
    case missingDeveloperTools
    case changedSinceScan
}
