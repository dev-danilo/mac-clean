import Foundation
import SystemTools

public enum PrivilegedCommand: Hashable, Sendable {
    case moveToTrash(URL)
    case tuneUp(TuneUpTask)
    case trashStartup(StartupTarget)
    case parkStartup(StartupTarget)
    case restoreStartup(StartupTarget)
}
