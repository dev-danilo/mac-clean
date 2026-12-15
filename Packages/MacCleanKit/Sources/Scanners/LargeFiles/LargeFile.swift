import Foundation

public struct LargeFile: Hashable, Identifiable, Sendable {
    public let url: URL
    public let size: UInt64
    public let lastUsed: Date
    public let kind: FileKind
    public let isPackage: Bool

    public var id: URL { url }

    public var name: String {
        url.lastPathComponent
    }

    public var folder: URL {
        url.deletingLastPathComponent()
    }

    public init(url: URL, size: UInt64, lastUsed: Date, kind: FileKind, isPackage: Bool) {
        self.url = url
        self.size = size
        self.lastUsed = lastUsed
        self.kind = kind
        self.isPackage = isPackage
    }
}
