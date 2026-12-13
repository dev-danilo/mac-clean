import FileWalker
import Synchronization

final class ProgressRecorder: Sendable {
    private let events = Mutex<[WalkProgress]>([])

    var recorded: [WalkProgress] {
        events.withLock { $0 }
    }

    func record(_ progress: WalkProgress) {
        events.withLock { $0.append(progress) }
    }
}
