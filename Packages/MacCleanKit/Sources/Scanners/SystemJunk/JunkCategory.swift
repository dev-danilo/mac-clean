public enum JunkCategory: String, CaseIterable, Comparable, Identifiable, Sendable {
    case appCaches
    case logs
    case xcode
    case unavailableSimulators
    case developerCaches
    case userCache
    case aiTools
    case oldAIVersions
    case incompleteDownloads
    case mailAttachments
    case iOSUpdates
    case deviceBackups
    case installers
    case buildArtifacts

    public var id: Self {
        self
    }

    public static func < (lhs: JunkCategory, rhs: JunkCategory) -> Bool {
        lhs.order < rhs.order
    }

    private var order: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
}
