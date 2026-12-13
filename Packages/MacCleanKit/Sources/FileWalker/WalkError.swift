public enum WalkError: Error, Equatable, Sendable {
    case unreachable(path: String, code: Int32)
    case notADirectory(path: String)
}
