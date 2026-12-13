import Foundation

public struct EntryAttributes: Sendable {
    public let kind: EntryKind
    public let allocatedSize: UInt64
    public let logicalSize: UInt64
    public let linkCount: UInt32
    let flags: UInt32
    let modifiedSeconds: Int64
    let accessedSeconds: Int64
    let addedSeconds: Int64

    public var modified: Date {
        Date(timeIntervalSince1970: TimeInterval(modifiedSeconds))
    }

    public var accessed: Date {
        Date(timeIntervalSince1970: TimeInterval(accessedSeconds))
    }

    public var added: Date? {
        addedSeconds > 0 ? Date(timeIntervalSince1970: TimeInterval(addedSeconds)) : nil
    }

    var hasHiddenFlag: Bool {
        flags & UInt32(UF_HIDDEN) != 0
    }

    func replacingAllocatedSize(with size: UInt64) -> EntryAttributes {
        EntryAttributes(
            kind: kind, allocatedSize: size, logicalSize: logicalSize, linkCount: linkCount, flags: flags,
            modifiedSeconds: modifiedSeconds, accessedSeconds: accessedSeconds, addedSeconds: addedSeconds
        )
    }
}
