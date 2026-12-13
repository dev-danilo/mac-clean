import Foundation

public protocol FileSystemInspecting: Sendable {
    func volume(containing url: URL) -> VolumeTraits?
    func bundleIdentifier(ofBundleAt url: URL) -> String?
}
