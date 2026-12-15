public enum ToolError: Error, Equatable, Sendable {
    case cancelled
    case timedOut
    case launchFailed(String)
}
