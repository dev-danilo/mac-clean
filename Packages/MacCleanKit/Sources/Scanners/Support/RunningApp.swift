import Foundation

public struct RunningApp: Equatable, Sendable {
    public let bundleIdentifier: String?
    public let name: String?
    public let bundleURL: URL?

    public init(bundleIdentifier: String?, name: String?, bundleURL: URL?) {
        self.bundleIdentifier = bundleIdentifier
        self.name = name
        self.bundleURL = bundleURL
    }

    public var displayName: String {
        name ?? bundleURL?.deletingPathExtension().lastPathComponent ?? bundleIdentifier ?? ""
    }
}
