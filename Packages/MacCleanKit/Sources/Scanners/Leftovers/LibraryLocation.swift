import Foundation

public enum LibraryLocation: String, CaseIterable, Sendable {
    case applicationSupport
    case caches
    case preferences
    case preferencesByHost
    case containers
    case groupContainers
    case savedState
    case logs
    case httpStorages
    case webKit
    case cookies
    case launchAgents
    case applicationScripts
    case plugIns
    case launchDaemons
    case privilegedHelperTools
    case systemPlugIns

    public var needsAdministrator: Bool {
        self == .launchDaemons || self == .privilegedHelperTools || self == .systemPlugIns
    }

    var isBundle: Bool {
        self == .plugIns || self == .systemPlugIns
    }

    var matchesByName: Bool {
        self == .applicationSupport || self == .caches || self == .logs
    }

    var isLaunchPlist: Bool {
        self == .launchAgents || self == .launchDaemons
    }

    var isOrphanSource: Bool {
        !needsAdministrator && !isBundle
    }

    private static let plugInFolders = [
        "Input Methods", "Internet Plug-Ins", "QuickLook", "Spotlight", "PreferencePanes", "Screen Savers", "Services",
        "Audio/Plug-Ins/Components", "Audio/Plug-Ins/HAL"
    ]

    func folders(home: URL, systemLibrary: URL) -> [URL] {
        let library = home.appending(path: "Library", directoryHint: .isDirectory)
        switch self {
        case .applicationSupport: return [library.appending(path: "Application Support")]
        case .caches: return [library.appending(path: "Caches")]
        case .preferences: return [library.appending(path: "Preferences")]
        case .preferencesByHost: return [library.appending(path: "Preferences/ByHost")]
        case .containers: return [library.appending(path: "Containers")]
        case .groupContainers: return [library.appending(path: "Group Containers")]
        case .savedState: return [library.appending(path: "Saved Application State")]
        case .logs: return [library.appending(path: "Logs")]
        case .httpStorages: return [library.appending(path: "HTTPStorages")]
        case .webKit: return [library.appending(path: "WebKit")]
        case .cookies: return [library.appending(path: "Cookies")]
        case .launchAgents: return [library.appending(path: "LaunchAgents")]
        case .applicationScripts: return [library.appending(path: "Application Scripts")]
        case .plugIns:
            return Self.plugInFolders.map { library.appending(path: $0) }
        case .systemPlugIns:
            return Self.plugInFolders.map { systemLibrary.appending(path: $0) }
        case .launchDaemons: return [systemLibrary.appending(path: "LaunchDaemons")]
        case .privilegedHelperTools: return [systemLibrary.appending(path: "PrivilegedHelperTools")]
        }
    }
}

extension LibraryLocation: Comparable {
    public static func < (lhs: LibraryLocation, rhs: LibraryLocation) -> Bool {
        lhs.order < rhs.order
    }

    var order: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
}
