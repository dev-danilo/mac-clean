import CleanCore
import Synchronization

final class ProgressLog: Sendable {
    private let storage = Mutex<[RemovalProgress]>([])

    var values: [RemovalProgress] {
        storage.withLock { $0 }
    }

    func append(_ progress: RemovalProgress) {
        storage.withLock { $0.append(progress) }
    }
}
