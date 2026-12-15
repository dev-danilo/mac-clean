import Foundation

public struct OrphanGroup: Identifiable, Sendable {
    public let bundleIdentifier: String
    public let leftovers: [Leftover]

    public var id: String {
        bundleIdentifier
    }

    public var name: String {
        bundleIdentifier.split(separator: ".").dropFirst()
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
    }

    public var totalSize: UInt64 {
        leftovers.reduce(0) { $0 &+ $1.size }
    }
}
