import Foundation
import SystemTools

struct OSAScriptRunner: AppleScriptRunning {
    private static let cancelledMarker = "(\(AppleScriptError.userCanceledCode))"

    private let runner: any ToolRunning

    init(runner: any ToolRunning = ToolRunner()) {
        self.runner = runner
    }

    func run(_ source: String) async throws(AppleScriptError) -> String {
        let output: ToolOutput
        do {
            output = try await runner.run(ToolInvocation(
                URL(filePath: "/usr/bin/osascript"), ["-"], input: Data(source.utf8), timeout: nil
            ))
        } catch {
            switch error {
            case .cancelled, .timedOut:
                throw .cancelled
            case .launchFailed(let message):
                throw .failed(message)
            }
        }
        guard output.succeeded else {
            let message = output.standardError.trimmingCharacters(in: .whitespacesAndNewlines)
            throw message.contains(Self.cancelledMarker) ? .cancelled : .failed(message)
        }
        let text = output.standardOutput
        return text.hasSuffix("\n") ? String(text.dropLast()) : text
    }
}
