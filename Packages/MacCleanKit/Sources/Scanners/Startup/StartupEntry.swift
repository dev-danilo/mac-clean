import Foundation
import SystemTools

public struct StartupEntry: Hashable, Identifiable, Sendable {
    public let plist: URL
    public let label: String?
    public let folder: StartupFolder
    public let isEnabled: Bool
    public let wasLoaded: Bool
    public let program: URL?
    public let ownerName: String?
    public let isOrphan: Bool

    public var id: URL {
        plist
    }

    public var name: String {
        label ?? plist.deletingPathExtension().lastPathComponent
    }
}
