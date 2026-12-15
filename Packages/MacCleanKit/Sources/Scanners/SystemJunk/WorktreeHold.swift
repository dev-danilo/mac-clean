public enum WorktreeHold: CaseIterable, Sendable {
    case uncommittedChanges
    case offDefaultBranch
    case locked
    case inUse
    case recentlyUsed
    case hasSubmodules
    case unverifiable
}
