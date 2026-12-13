import Foundation
import Synchronization

final class OutputBuffer: Sendable {
    private let storage = Mutex(Data())

    var data: Data {
        storage.withLock { $0 }
    }

    func store(_ data: Data) {
        storage.withLock { $0 = data }
    }
}
