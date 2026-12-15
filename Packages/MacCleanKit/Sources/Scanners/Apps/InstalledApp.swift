import Foundation

public struct InstalledApp: Hashable, Identifiable, Sendable {
    public let url: URL
    public let bundleIdentifier: String?
    public let name: String
    public let version: String?

    public var id: URL {
        url
    }

    public var isApple: Bool {
        bundleIdentifier?.lowercased().hasPrefix("com.apple.") ?? false
    }
}
