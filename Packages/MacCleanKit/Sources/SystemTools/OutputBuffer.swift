import Foundation
import Synchronization

final class OutputBuffer: Sendable {
    private let storage = Mutex(Data())

    var data: Data {
        storage.withLock { $0 }
    }

    func drain(_ handle: FileHandle) {
        while true {
            let chunk = handle.availableData
            guard !chunk.isEmpty else { return }
            storage.withLock { $0.append(chunk) }
        }
    }
}
