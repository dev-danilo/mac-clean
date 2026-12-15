import Foundation

public struct Leftover: Hashable, Sendable {
    public let url: URL
    public let size: UInt64
    public let location: LibraryLocation
    public let isShared: Bool
    public let isExactMatch: Bool

    public var isCheckedByDefault: Bool {
        !isShared && isExactMatch
    }
}
