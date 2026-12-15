import Foundation

public enum JunkDetail: Equatable, Sendable {
    case ownerIsOpen(String)
    case versionInUse
    case recentlyModified
    case installer(appName: String)
    case deviceBackup(deviceName: String?, date: Date?)
    case idleProject(name: String, days: Int)
    case simulator(name: String, runtime: String)
    case worktree(repository: String, branch: String?)
}
