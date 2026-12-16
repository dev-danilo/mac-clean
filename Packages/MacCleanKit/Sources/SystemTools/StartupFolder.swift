public enum StartupFolder: String, CaseIterable, Sendable {
    case userAgents
    case localAgents
    case localDaemons

    public var directoryName: String {
        self == .localDaemons ? "LaunchDaemons" : "LaunchAgents"
    }

    public var needsAdministrator: Bool {
        self != .userAgents
    }
}
