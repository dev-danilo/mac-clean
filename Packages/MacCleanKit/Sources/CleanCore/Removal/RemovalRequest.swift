import Foundation

public struct RemovalRequest: Hashable, Sendable {
    public let url: URL
    public let allocatedSize: UInt64

    public init(url: URL, allocatedSize: UInt64) {
        self.url = url
        self.allocatedSize = allocatedSize
    }
}
