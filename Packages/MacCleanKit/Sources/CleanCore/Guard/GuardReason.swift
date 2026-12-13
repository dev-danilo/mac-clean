public enum GuardReason: String, CaseIterable, Sendable {
    case invalidPath
    case system
    case userFolder
    case keychains
    case mail
    case messages
    case photos
    case iCloudDrive
    case cloudStorage
    case otherUser
    case ownApp
    case appleApp
    case appleCache
    case volumeRoot
    case timeMachine
    case readOnlyVolume
    case networkVolume
    case protectedByUser
}
