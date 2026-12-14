import Foundation
import Synchronization

final class SystemFileInspector: FileSystemInspecting {
    private static let volumeKeys: Set<URLResourceKey> = [
        .volumeURLKey, .volumeIsReadOnlyKey, .volumeIsLocalKey, .volumeIsRootFileSystemKey, .volumeIsBrowsableKey,
        .volumeUUIDStringKey
    ]

    private static let timeMachineSuffixes = [".backup", ".previous", ".inprogress"]

    private let timeMachineVolumes = Mutex<[String: Bool]>([:])

    init() {}

    func volume(containing url: URL) -> VolumeTraits? {
        var current = url
        while true {
            if let values = try? current.resourceValues(forKeys: Self.volumeKeys), let root = values.volume {
                return VolumeTraits(
                    root: root,
                    isBootVolume: values.volumeIsRootFileSystem ?? false,
                    isReadOnly: values.volumeIsReadOnly ?? true,
                    isNetwork: !(values.volumeIsLocal ?? false),
                    isTimeMachine: isTimeMachine(root, identifier: values.volumeUUIDString),
                    isBrowsable: values.volumeIsBrowsable ?? false
                )
            }
            let parent = current.deletingLastPathComponent()
            guard parent.path(percentEncoded: false) != current.path(percentEncoded: false) else { return nil }
            current = parent
        }
    }

    func bundleIdentifier(ofBundleAt url: URL) -> String? {
        let infoURL = url.appending(path: "Contents/Info.plist")
        guard
            let data = try? Data(contentsOf: infoURL),
            let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }
        return info["CFBundleIdentifier"] as? String
    }

    private func isTimeMachine(_ root: URL, identifier: String?) -> Bool {
        let path = root.path(percentEncoded: false)
        let key = identifier.map { "\($0) \(path)" } ?? path
        if let known = timeMachineVolumes.withLock({ $0[key] }) {
            return known
        }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []
        let result = names.contains { name in
            let folded = name.lowercased()
            return folded == "backups.backupdb" || Self.timeMachineSuffixes.contains { folded.hasSuffix($0) }
        }
        timeMachineVolumes.withLock { $0[key] = result }
        return result
    }
}
