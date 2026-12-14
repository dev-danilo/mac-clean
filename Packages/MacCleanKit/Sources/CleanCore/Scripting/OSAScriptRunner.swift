import Foundation
import Synchronization

struct OSAScriptRunner: AppleScriptRunning {
    func run(_ source: String) async throws(AppleScriptError) -> String {
        let script = RunningScript()
        let result = await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Result<String, AppleScriptError>, Never>) in
                DispatchQueue.global(qos: .userInitiated).async {
                    continuation.resume(returning: script.execute(source))
                }
            }
        } onCancel: {
            script.cancel()
        }
        return try result.get()
    }
}

private final class RunningScript: Sendable {
    private static let cancelledMarker = "(\(AppleScriptError.userCanceledCode))"

    private let state = Mutex<(process: Process?, isCancelled: Bool)>((nil, false))

    func cancel() {
        let process = state.withLock { state in
            state.isCancelled = true
            return state.process
        }
        process?.terminate()
    }

    func execute(_ source: String) -> Result<String, AppleScriptError> {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/osascript")
        process.arguments = ["-"]
        let input = Pipe()
        let output = Pipe()
        let errors = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors

        let launchError: AppleScriptError? = state.withLock { state in
            guard !state.isCancelled else { return .cancelled }
            do {
                try process.run()
            } catch {
                return .failed(error.localizedDescription)
            }
            state.process = process
            return nil
        }
        if let launchError {
            return .failure(launchError)
        }

        let errorReader = errors.fileHandleForReading
        let errorBuffer = OutputBuffer()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .utility).async {
            errorBuffer.store(errorReader.readDataToEndOfFile())
            group.leave()
        }

        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try? input.fileHandleForWriting.write(contentsOf: Data(source.utf8))
        try? input.fileHandleForWriting.close()
        let outputData = output.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()

        let wasCancelled = state.withLock { state in
            state.process = nil
            return state.isCancelled
        }
        guard !wasCancelled else { return .failure(.cancelled) }
        guard process.terminationStatus == 0 else {
            let message = String(decoding: errorBuffer.data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            return .failure(message.contains(Self.cancelledMarker) ? .cancelled : .failed(message))
        }
        let text = String(decoding: outputData, as: UTF8.self)
        return .success(text.hasSuffix("\n") ? String(text.dropLast()) : text)
    }
}
