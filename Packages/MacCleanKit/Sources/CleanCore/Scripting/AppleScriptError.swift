public enum AppleScriptError: Error, Equatable, Sendable {
    case cancelled
    case failed(String)
}
