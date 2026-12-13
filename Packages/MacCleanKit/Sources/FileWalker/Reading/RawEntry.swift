struct RawEntry: Sendable {
    let nameStart: Int
    let nameLength: Int
    let attributes: EntryAttributes
    let device: Int32
    let fileID: UInt64
    let isMountPoint: Bool

    var kind: EntryKind {
        attributes.kind
    }
}
