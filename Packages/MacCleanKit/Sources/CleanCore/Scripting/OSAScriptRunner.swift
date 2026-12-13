import Foundation

public struct OSAScriptRunner: AppleScriptRunning {
    private static let cancelledCode = "(-128)"

    public init() {}

    public func run(_ source: String) async throws(AppleScriptError) -> String {
        let result = await withCheckedContinuation { (continuation: CheckedContinuation<Result<String, AppleScriptError>, Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: Self.execute(source))
            }
        }
        return try result.get()
    }

    private static func execute(_ source: String) -> Result<String, AppleScriptError> {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/osascript")
        process.arguments = ["-"]
        let input = Pipe()
        let output = Pipe()
        let errors = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors

        do {
            try process.run()
        } catch {
            return .failure(.failed(error.localizedDescription))
        }

        let errorReader = errors.fileHandleForReading
        let errorBuffer = OutputBuffer()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .utility).async {
            errorBuffer.store(errorReader.readDataToEndOfFile())
            group.leave()
        }

        input.fileHandleForWriting.write(Data(source.utf8))
        try? input.fileHandleForWriting.close()
        let outputData = output.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let message = String(decoding: errorBuffer.data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            return .failure(message.contains(cancelledCode) ? .cancelled : .failed(message))
        }
        let text = String(decoding: outputData, as: UTF8.self)
        return .success(text.hasSuffix("\n") ? String(text.dropLast()) : text)
    }
}
