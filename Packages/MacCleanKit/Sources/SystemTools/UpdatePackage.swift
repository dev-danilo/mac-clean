import Foundation

public struct UpdatePackage: Hashable, Sendable {
    public enum Checksum: Hashable, Sendable {
        case sha256(String)
        case sha512(String)
        case edSignature(signature: String, publicKey: String)
    }

    public let url: URL
    public let checksum: Checksum?

    public init(url: URL, checksum: Checksum? = nil) {
        self.url = url
        self.checksum = checksum
    }

    public static func isInstallable(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && ["zip", "dmg"].contains(url.pathExtension.lowercased())
    }
}
