import CleanCore

extension CleanupSession {
    var finishedResult: CleanupResult? {
        if case .finished(let result) = phase { result } else { nil }
    }
}
