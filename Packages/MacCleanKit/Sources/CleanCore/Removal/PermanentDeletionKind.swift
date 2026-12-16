public enum PermanentDeletionKind: Equatable, Sendable {
    case trashContents
    case externalVolumeJunk(volume: String)
}
