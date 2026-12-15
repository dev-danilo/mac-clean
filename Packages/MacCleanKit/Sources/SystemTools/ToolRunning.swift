public protocol ToolRunning: Sendable {
    func run(_ invocation: ToolInvocation) async throws(ToolError) -> ToolOutput
}
