import Foundation

nonisolated struct ScanVolume: Hashable, Identifiable, Sendable {
    let url: URL
    let name: String
    let isHome: Bool

    var id: URL { url }

    static func available() -> [ScanVolume] {
        let home = ScanVolume(url: URL.homeDirectory, name: "Home", isHome: true)
        let keys: [URLResourceKey] = [.volumeNameKey, .volumeIsInternalKey, .volumeIsLocalKey, .volumeIsRootFileSystemKey]
        let mounted = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        let external = mounted.compactMap { url -> ScanVolume? in
            guard let values = try? url.resourceValues(forKeys: Set(keys)),
                  values.volumeIsRootFileSystem != true,
                  values.volumeIsLocal == true,
                  values.volumeIsInternal != true
            else { return nil }
            return ScanVolume(url: url, name: values.volumeName ?? url.lastPathComponent, isHome: false)
        }
        return [home] + external
    }
}
