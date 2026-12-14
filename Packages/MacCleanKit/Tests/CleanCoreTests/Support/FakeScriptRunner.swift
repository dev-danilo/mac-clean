@testable import CleanCore
import Synchronization

final class FakeScriptRunner: AppleScriptRunning {
    private let response: Result<String, AppleScriptError>
    private let sources = Mutex<[String]>([])

    init(output: String) {
        response = .success(output)
    }

    init(error: AppleScriptError) {
        response = .failure(error)
    }

    var receivedSources: [String] {
        sources.withLock { $0 }
    }

    func run(_ source: String) async throws(AppleScriptError) -> String {
        sources.withLock { $0.append(source) }
        return try response.get()
    }
}
