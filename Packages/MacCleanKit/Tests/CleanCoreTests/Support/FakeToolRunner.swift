import SystemTools
import Synchronization

final class FakeToolRunner: ToolRunning {
    private let responses: [String: ToolOutput]
    private let invocations = Mutex<[String]>([])

    init(responses: [String: ToolOutput] = [:]) {
        self.responses = responses
    }

    var calls: [String] {
        invocations.withLock { $0 }
    }

    func run(_ invocation: ToolInvocation) async throws(ToolError) -> ToolOutput {
        let call = ([invocation.executable.lastPathComponent] + invocation.arguments).joined(separator: " ")
        invocations.withLock { $0.append(call) }
        return responses[call] ?? ToolOutput(status: 1, standardOutput: "", standardError: "no such tool")
    }

    static func succeeded(_ output: String = "") -> ToolOutput {
        ToolOutput(status: 0, standardOutput: output, standardError: "")
    }
}
