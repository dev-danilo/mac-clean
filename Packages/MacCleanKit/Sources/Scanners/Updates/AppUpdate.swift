import Foundation
import SystemTools

public enum UpdateSource: String, Sendable {
    case sparkle
    case appStore
    case homebrew
    case electron
}

public struct AppUpdate: Hashable, Identifiable, Sendable {
    public let app: URL
    public let bundleIdentifier: String
    public let name: String
    public let installedVersion: String
    public let newVersion: String
    public let source: UpdateSource
    public let package: UpdatePackage?
    public let notes: URL?
    public let summary: String?
    public let page: URL?

    public var id: URL {
        app
    }
}

struct Release: Equatable, Sendable {
    var version: String
    var build: String?
    var package: UpdatePackage?
    var notes: URL?
    var summary: String?
    var page: URL?
}

struct UpdateCandidate: Sendable {
    let url: URL
    let bundleIdentifier: String
    let name: String
    let version: String
    let build: String?
    let isFromAppStore: Bool
    let feed: URL?
    let publicKey: String?
    let electron: [String: String]?

    func isOutdated(by release: Release) -> Bool {
        if let newBuild = release.build, let build {
            return VersionNumber.isNewer(newBuild, than: build)
        }
        return VersionNumber.isNewer(release.version, than: version)
    }
}

extension URL {
    static func web(_ text: String?) -> URL? {
        guard let text, let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        return url.scheme?.lowercased() == "https" ? url : nil
    }
}
