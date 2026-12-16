public enum StartupError: Error, Equatable, Sendable {
    case cancelled
    case refused(GuardReason)
    case occupied
    case invalidItem
    case failed(String)
}
