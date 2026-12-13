public protocol AppleScriptRunning: Sendable {
    func run(_ source: String) async throws(AppleScriptError) -> String
}
