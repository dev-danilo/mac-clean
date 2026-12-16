import Foundation

public enum PrivilegedCommand: Hashable, Sendable {
    case moveToTrash(URL)
    case trashStartup(StartupTarget)
    case parkStartup(StartupTarget)
    case restoreStartup(StartupTarget)
}
