import Foundation

public struct AppFootprint: Identifiable, Sendable {
    public let app: InstalledApp
    public let appSize: UInt64
    public let leftovers: [Leftover]

    public init(app: InstalledApp, appSize: UInt64, leftovers: [Leftover]) {
        self.app = app
        self.appSize = appSize
        self.leftovers = leftovers
    }

    public var id: URL {
        app.url
    }

    public var totalSize: UInt64 {
        leftovers.reduce(appSize) { $0 &+ $1.size }
    }
}
