import Foundation
import Synchronization

public final class IgnoredUpdatesStore: Sendable {
    private let fileURL: URL
    private let versions: Mutex<[String: Set<String>]>

    public init(fileURL: URL) {
        self.fileURL = fileURL
        versions = Mutex((try? JSONFile.load([String: Set<String>].self, from: fileURL)) ?? [:])
    }

    public func isIgnored(_ version: String, of bundleIdentifier: String) -> Bool {
        versions.withLock { $0[bundleIdentifier]?.contains(version) == true }
    }

    public func ignore(_ version: String, of bundleIdentifier: String) throws {
        try versions.withLock { versions in
            var updated = versions
            updated[bundleIdentifier, default: []].insert(version)
            try JSONFile.save(updated, to: fileURL)
            versions = updated
        }
    }
}
