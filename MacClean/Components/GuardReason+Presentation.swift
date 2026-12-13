import CleanCore
import Foundation

extension GuardReason {
    var explanation: LocalizedStringResource {
        switch self {
        case .invalidPath: "The path could not be checked"
        case .system: "System folder"
        case .userFolder: "Standard folder of your home"
        case .keychains: "Keychains"
        case .mail: "Mail data"
        case .messages: "Messages data"
        case .photos: "Photos library"
        case .iCloudDrive: "iCloud Drive"
        case .cloudStorage: "Cloud storage folder"
        case .otherUser: "Another user's folder"
        case .ownApp: "MacClean itself"
        case .appleApp: "Apple app"
        case .appleCache: "macOS cache for iCloud, Keychains or Home"
        case .volumeRoot: "Root of a disk"
        case .timeMachine: "Time Machine disk"
        case .readOnlyVolume: "Read-only disk"
        case .networkVolume: "Network disk"
        case .protectedByUser: "Protected by you"
        }
    }
}
