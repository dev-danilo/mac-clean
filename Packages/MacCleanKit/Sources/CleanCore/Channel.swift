public enum Channel: Int, CaseIterable, Identifiable, Sendable {
    case home
    case systemJunk
    case spaceLens
    case largeAndOld
    case uninstaller
    case leftovers
    case trash
    case appUpdater
    case duplicates
    case loginItems
    case tuneUp
    case disks

    public var id: Int { rawValue }

    public var number: String {
        rawValue < 10 ? "0\(rawValue)" : "\(rawValue)"
    }

    public var shortcut: ChannelShortcut {
        ChannelShortcut(digit: rawValue % 10, requiresOption: rawValue >= 10)
    }

    public var group: ChannelGroup {
        switch self {
        case .home:
            .overview
        case .systemJunk, .spaceLens, .largeAndOld, .trash, .duplicates:
            .cleanup
        case .uninstaller, .leftovers, .appUpdater, .loginItems:
            .applications
        case .tuneUp, .disks:
            .system
        }
    }
}
