import SystemTools
import Foundation
import Synchronization

final class RecordingToolRunner: ToolRunning {
    private let responses: [String: ToolOutput]
    private let invocations = Mutex<[[String]]>([])

    init(responses: [String: ToolOutput] = [:]) {
        self.responses = responses
    }

    var calls: [[String]] {
        invocations.withLock { $0 }
    }

    func run(_ invocation: ToolInvocation) async throws(ToolError) -> ToolOutput {
        let call = [invocation.executable.lastPathComponent] + invocation.arguments
        invocations.withLock { $0.append(call) }
        return responses[call.joined(separator: " ")] ?? ToolOutput(status: 1, standardOutput: "", standardError: "unexpected")
    }
}
