public enum Browser: String, CaseIterable, Sendable {
    case safari
    case chrome
    case arc
    case brave
    case edge
    case firefox

    public var bundleIdentifiers: [String] {
        switch self {
        case .safari: ["com.apple.Safari"]
        case .chrome: ["com.google.Chrome"]
        case .arc: ["company.thebrowser.Browser"]
        case .brave: ["com.brave.Browser"]
        case .edge: ["com.microsoft.edgemac"]
        case .firefox: ["org.mozilla.firefox", "org.mozilla.firefoxdeveloperedition", "org.mozilla.nightly"]
        }
    }

    public var displayName: String {
        switch self {
        case .safari: "Safari"
        case .chrome: "Google Chrome"
        case .arc: "Arc"
        case .brave: "Brave"
        case .edge: "Microsoft Edge"
        case .firefox: "Firefox"
        }
    }

    public var chromiumSupportPath: String? {
        switch self {
        case .chrome: "Google/Chrome"
        case .arc: "Arc/User Data"
        case .brave: "BraveSoftware/Brave-Browser"
        case .edge: "Microsoft Edge"
        case .safari, .firefox: nil
        }
    }
}

public enum PrivacyKind: String, CaseIterable, Sendable {
    case history
    case cookies
    case cache
}
