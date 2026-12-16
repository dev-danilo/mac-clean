struct SpaceTreeNode: Sendable {
    struct Flags: OptionSet, Sendable {
        let rawValue: UInt8

        static let package = Flags(rawValue: 1 << 0)
        static let inaccessible = Flags(rawValue: 1 << 1)
        static let otherVolume = Flags(rawValue: 1 << 2)
        static let removed = Flags(rawValue: 1 << 3)
    }

    var size: UInt64
    var childStart: UInt32
    var childCount: UInt32
    var nameLocation: UInt32
    var nameLength: UInt16
    var kind: EntryKind
    var flags: Flags
}
