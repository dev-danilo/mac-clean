public struct PrivilegedResult: Equatable, Sendable {
    public enum Outcome: Equatable, Sendable {
        case succeeded
        case failed(status: Int32, message: String)
        case refused(GuardReason)
        case notReported
    }

    public let command: PrivilegedCommand
    public let outcome: Outcome
}
