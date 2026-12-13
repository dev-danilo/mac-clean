public enum EntryKind: UInt8, BitwiseCopyable, Sendable {
    case file
    case directory
    case symbolicLink
    case other
}
