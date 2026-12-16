public enum TuneUpTask: String, CaseIterable, Identifiable, Sendable {
    case dns
    case spotlight
    case openWith
    case quickLook
    case fonts
    case snapshots
    case memory
    case disk

    public var id: String {
        rawValue
    }

    public var needsAdministrator: Bool {
        switch self {
        case .dns, .spotlight, .snapshots, .memory: true
        case .openWith, .quickLook, .fonts, .disk: false
        }
    }

    public var isSelectedByDefault: Bool {
        self == .dns || self == .disk
    }
}
