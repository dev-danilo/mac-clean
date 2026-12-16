import Foundation
import SystemTools

public struct InstalledApp: Hashable, Identifiable, Sendable {
    public enum Origin: Sendable {
        case appStore
        case installer
        case dragged
    }

    public let url: URL
    public let bundleIdentifier: String?
    public let name: String
    public let version: String?
    public let origin: Origin
    public let teamIdentifier: String?
    public let privilegedHelpers: [String]
    public let isSecuritySoftware: Bool
    public let vendorUninstaller: URL?

    init(
        url: URL,
        bundleIdentifier: String?,
        name: String,
        version: String?,
        origin: Origin = .dragged,
        teamIdentifier: String? = nil,
        privilegedHelpers: [String] = [],
        isSecuritySoftware: Bool = false,
        vendorUninstaller: URL? = nil
    ) {
        self.url = url
        self.bundleIdentifier = bundleIdentifier
        self.name = name
        self.version = version
        self.origin = origin
        self.teamIdentifier = teamIdentifier
        self.privilegedHelpers = privilegedHelpers
        self.isSecuritySoftware = isSecuritySoftware
        self.vendorUninstaller = vendorUninstaller
    }

    public var id: URL {
        url
    }

    public var isApple: Bool {
        bundleIdentifier.map(AppleIdentifier.matches) ?? false
    }

    public var needsFinder: Bool {
        origin != .dragged
    }
}
