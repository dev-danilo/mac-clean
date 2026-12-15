import Foundation

public struct CleanupStep: Sendable {
    public enum Route: Equatable, Sendable {
        case trash
        case permanent(PermanentDeletionKind)
        case trashAsAdministrator(prompt: String)
        case trashWithFinder
        case gitWorktree(commonDirectory: URL)
        case unavailableSimulators

        public var deletesPermanently: Bool {
            switch self {
            case .permanent, .gitWorktree, .unavailableSimulators: true
            case .trash, .trashAsAdministrator, .trashWithFinder: false
            }
        }

        var needsHoldFromSession: Bool {
            switch self {
            case .gitWorktree, .unavailableSimulators: true
            case .trash, .permanent, .trashAsAdministrator, .trashWithFinder: false
            }
        }
    }

    public let route: Route
    public let requests: [RemovalRequest]
    public let isPrerequisite: Bool

    public init(route: Route, requests: [RemovalRequest], isPrerequisite: Bool = false) {
        self.route = route
        self.requests = requests
        self.isPrerequisite = isPrerequisite
    }
}
