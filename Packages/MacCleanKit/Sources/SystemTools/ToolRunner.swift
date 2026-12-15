import Foundation
import Synchronization

public struct ToolRunner: ToolRunning {
    public init() {}

    public func run(_ invocation: ToolInvocation) async throws(ToolError) -> ToolOutput {
        let tool = RunningTool()
        let result = await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Result<ToolOutput, ToolError>, Never>) in
                DispatchQueue.global(qos: .userInitiated).async {
                    continuation.resume(returning: tool.execute(invocation))
                }
            }
        } onCancel: {
            tool.stop(.cancelled)
        }
        return try result.get()
    }
}

private final class RunningTool: Sendable {
    private static let inheritedKeys = ["HOME", "USER", "LOGNAME", "TMPDIR"]
    private static let fixedPath = "/usr/bin:/bin:/usr/sbin:/sbin"
    private static let killDelay = DispatchTimeInterval.seconds(2)
    private static let drainDelay = DispatchTimeInterval.seconds(2)

    private enum Phase {
        case waiting
        case running(Process)
        case finished
    }

    private let state = Mutex<(phase: Phase, stopReason: ToolError?)>((.waiting, nil))

    func stop(_ reason: ToolError) {
        let process: Process? = state.withLock { state in
            switch state.phase {
            case .finished:
                return nil
            case .waiting:
                state.stopReason = state.stopReason ?? reason
                return nil
            case .running(let process):
                state.stopReason = state.stopReason ?? reason
                return process
            }
        }
        guard let process, process.isRunning else { return }
        let identifier = process.processIdentifier
        process.terminate()
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + Self.killDelay) { [self] in
            forceKill(identifier)
        }
    }

    private func forceKill(_ identifier: pid_t) {
        state.withLock { state in
            guard case .running(let process) = state.phase, process.isRunning, process.processIdentifier == identifier else { return }
            kill(identifier, SIGKILL)
        }
    }

    func execute(_ invocation: ToolInvocation) -> Result<ToolOutput, ToolError> {
        let process = Process()
        process.executableURL = invocation.executable
        process.arguments = invocation.arguments
        process.environment = Self.environment(adding: invocation.environment)
        let input = Pipe()
        let output = Pipe()
        let errors = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors

        let launchError: ToolError? = state.withLock { state in
            if let reason = state.stopReason {
                state.phase = .finished
                return reason
            }
            do {
                try process.run()
            } catch {
                state.phase = .finished
                return .launchFailed(error.localizedDescription)
            }
            state.phase = .running(process)
            return nil
        }
        if let launchError {
            return .failure(launchError)
        }

        let timer = invocation.timeout.map { timeout in
            let item = DispatchWorkItem { [self] in stop(.timedOut) }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout / .seconds(1), execute: item)
            return item
        }

        let outputBuffer = OutputBuffer()
        let errorBuffer = OutputBuffer()
        let readers = DispatchGroup()
        for (handle, buffer) in [(output.fileHandleForReading, outputBuffer), (errors.fileHandleForReading, errorBuffer)] {
            readers.enter()
            DispatchQueue.global(qos: .utility).async {
                buffer.drain(handle)
                readers.leave()
            }
        }

        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        if let data = invocation.input {
            try? input.fileHandleForWriting.write(contentsOf: data)
        }
        try? input.fileHandleForWriting.close()
        process.waitUntilExit()
        let stopReason = state.withLock { state in
            state.phase = .finished
            return state.stopReason
        }
        timer?.cancel()
        _ = readers.wait(timeout: .now() + Self.drainDelay)

        if let stopReason {
            return .failure(stopReason)
        }
        return .success(ToolOutput(
            status: process.terminationStatus,
            standardOutput: String(decoding: outputBuffer.data, as: UTF8.self),
            standardError: String(decoding: errorBuffer.data, as: UTF8.self)
        ))
    }

    private static func environment(adding values: [String: String]) -> [String: String] {
        let current = ProcessInfo.processInfo.environment
        var environment = ["PATH": fixedPath]
        for key in inheritedKeys {
            environment[key] = current[key]
        }
        return environment.merging(values) { $1 }
    }
}
