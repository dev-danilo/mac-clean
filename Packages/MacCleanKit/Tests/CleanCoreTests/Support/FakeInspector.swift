import Foundation
import CleanCore

struct FakeInspector: FileSystemInspecting {
    static let bootVolume = VolumeTraits(
        root: URL(filePath: "/"), isBootVolume: true, isReadOnly: false, isNetwork: false, isTimeMachine: false
    )

    var volumes: [VolumeTraits] = []
    var bundleIdentifiers: [String: String] = [:]

    func volume(containing url: URL) -> VolumeTraits? {
        let path = Self.trimmed(url)
        let matches = volumes.filter { volume in
            let root = Self.trimmed(volume.root)
            return path == root || path.hasPrefix(root + "/")
        }
        return matches.max { Self.trimmed($0.root).count < Self.trimmed($1.root).count } ?? Self.bootVolume
    }

    func bundleIdentifier(ofBundleAt url: URL) -> String? {
        bundleIdentifiers[Self.trimmed(url)]
    }

    static func volume(_ path: String, boot: Bool = false, readOnly: Bool = false, network: Bool = false, timeMachine: Bool = false) -> VolumeTraits {
        VolumeTraits(root: URL(filePath: path), isBootVolume: boot, isReadOnly: readOnly, isNetwork: network, isTimeMachine: timeMachine)
    }

    static func trimmed(_ url: URL) -> String {
        let path = url.path(percentEncoded: false)
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
