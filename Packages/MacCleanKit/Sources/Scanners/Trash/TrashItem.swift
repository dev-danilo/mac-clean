import Foundation

public struct TrashItem: Hashable, Identifiable, Sendable {
    public let url: URL
    public let size: UInt64
    public let trashedAt: Date?

    public var id: URL { url }

    public var name: String {
        url.lastPathComponent
    }

    public init(url: URL, size: UInt64, trashedAt: Date?) {
        self.url = url
        self.size = size
        self.trashedAt = trashedAt
    }
}
