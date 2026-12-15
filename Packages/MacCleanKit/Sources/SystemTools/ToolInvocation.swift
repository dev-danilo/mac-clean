import Foundation

public struct ToolInvocation: Sendable {
    public let executable: URL
    public let arguments: [String]
    public let environment: [String: String]
    public let input: Data?
    public let timeout: Duration?

    public init(
        _ executable: URL,
        _ arguments: [String],
        environment: [String: String] = [:],
        input: Data? = nil,
        timeout: Duration? = .seconds(30)
    ) {
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
        self.input = input
        self.timeout = timeout
    }
}
