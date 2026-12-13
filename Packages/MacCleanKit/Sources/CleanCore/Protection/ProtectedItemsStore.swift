import Foundation
import Synchronization

public final class ProtectedItemsStore: Sendable {
    private let fileURL: URL
    private let paths: Mutex<[NormalizedPath]>

    public init(fileURL: URL) throws {
        self.fileURL = fileURL
        let stored = try JSONFile.load([String].self, from: fileURL) ?? []
        paths = Mutex(stored.map(NormalizedPath.init))
    }

    public var items: [URL] {
        paths.withLock { $0.map(\.url) }
    }

    public func protect(_ url: URL) throws {
        guard let path = NormalizedPath(resolving: url) else { return }
        try update { current in
            guard !current.contains(where: { $0.isSameItem(as: path) }) else { return false }
            current.append(path)
            return true
        }
    }

    public func unprotect(_ url: URL) throws {
        guard let path = NormalizedPath(resolving: url) else { return }
        try update { current in
            let count = current.count
            current.removeAll { $0.isSameItem(as: path) }
            return current.count != count
        }
    }

    public func isProtected(_ url: URL) -> Bool {
        guard let path = NormalizedPath(resolving: url) else { return false }
        return paths.withLock { current in
            current.contains { path.isSameItem(as: $0) || path.isDescendant(of: $0) }
        }
    }

    func touches(_ path: NormalizedPath) -> Bool {
        paths.withLock { current in
            current.contains { path.isSameItem(as: $0) || path.isDescendant(of: $0) || $0.isDescendant(of: path) }
        }
    }

    private func update(_ change: (inout [NormalizedPath]) -> Bool) throws {
        try paths.withLock { current in
            var next = current
            guard change(&next) else { return }
            try JSONFile.save(next.map(\.path), to: fileURL)
            current = next
        }
    }
}
