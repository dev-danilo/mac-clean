import Foundation

public struct AppInventory: Sendable {
    public let folders: [URL]

    public init(folders: [URL]) {
        self.folders = folders
    }

    public static func standardFolders(home: URL) -> [URL] {
        [URL(filePath: "/Applications", directoryHint: .isDirectory), home.appending(path: "Applications", directoryHint: .isDirectory)]
    }

    public func scan() -> [InstalledApp] {
        var seen = Set<String>()
        var apps: [InstalledApp] = []
        for folder in folders {
            for url in Self.bundles(in: folder, depth: 2) where seen.insert(url.path(percentEncoded: false).lowercased()).inserted {
                apps.append(Self.app(at: url))
            }
        }
        return apps
    }

    private static func bundles(in folder: URL, depth: Int) -> [URL] {
        FolderListing.items(in: folder).flatMap { item -> [URL] in
            guard item.isDirectory, !item.isSymbolicLink else { return [] }
            if item.fileExtension == "app" {
                return [item.url]
            }
            return depth > 1 ? bundles(in: item.url, depth: depth - 1) : []
        }
    }

    private static func app(at url: URL) -> InstalledApp {
        let info = BundleInfo(bundle: url)
        let fileName = url.deletingPathExtension().lastPathComponent
        return InstalledApp(
            url: url,
            bundleIdentifier: info?.bundleIdentifier,
            name: info?.string("CFBundleDisplayName") ?? info?.string("CFBundleName") ?? fileName,
            version: info?.version
        )
    }
}
