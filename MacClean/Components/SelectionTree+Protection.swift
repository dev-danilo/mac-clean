import CleanCore
import Foundation

extension SelectionTree {
    mutating func protect(_ keys: Set<String>, in store: ProtectedItemsStore) -> String? {
        var protected: [NodeID] = []
        var failure: String?
        for id in keys.compactMap(id(forKey:)) {
            guard let url = url(of: id) else { continue }
            do {
                try store.protect(url)
                protected.append(id)
            } catch {
                failure = error.localizedDescription
            }
        }
        self = removing(protected)
        return failure
    }
}
