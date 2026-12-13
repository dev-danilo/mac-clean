import CleanCore
import Foundation

nonisolated enum ExampleFixture {
    private struct File {
        let group: ExampleGroup
        let path: String
        let size: Int
    }

    static let root = URL.temporaryDirectory.appending(path: "MacClean Example", directoryHint: .isDirectory)

    private static let lockedName = "Keep Me.txt"
    private static let files = [
        File(group: .caches, path: "Caches/com.example.editor/index.db", size: 1_200_000),
        File(group: .caches, path: "Caches/com.example.editor/thumbnails.cache", size: 600_000),
        File(group: .caches, path: "Caches/com.example.editor/session.plist", size: 8_000),
        File(group: .caches, path: "Caches/com.example.browser/cache.db", size: 2_400_000),
        File(group: .caches, path: "Caches/com.example.browser/favicons.db", size: 300_000),
        File(group: .logs, path: "Logs/example.log", size: 150_000),
        File(group: .logs, path: "Logs/example.old.log", size: 900_000),
        File(group: .downloads, path: "Downloads/Installer.dmg", size: 4_000_000),
        File(group: .downloads, path: "Downloads/Archive.zip", size: 1_500_000),
        File(group: .downloads, path: "Downloads/\(lockedName)", size: 2_000)
    ]

    @concurrent
    static func create() async throws {
        let manager = FileManager.default
        for file in files {
            let url = root.appending(path: file.path)
            guard !manager.fileExists(atPath: url.path(percentEncoded: false)) else { continue }
            try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 0x2A, count: file.size).write(to: url)
        }
    }

    @concurrent
    static func entries(added: [URL], protectedItems: ProtectedItemsStore?) async -> [SelectionEntry<ExampleItem>] {
        let isVisible: (URL) -> Bool = { url in
            FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) && protectedItems?.isProtected(url) != true
        }
        let groups = ExampleGroup.allCases.filter { $0 != .added }.map { group in
            SelectionEntry(
                key: group.rawValue,
                payload: ExampleItem.group(group),
                isChecked: group != .downloads,
                children: group == .caches ? cacheFolders(isVisible: isVisible) : plainFiles(in: group, isVisible: isVisible)
            )
        }
        let handPicked = added.filter { protectedItems?.isProtected($0) != true }.map { url in
            SelectionEntry(key: "added:\(url.path(percentEncoded: false))", payload: ExampleItem.added(url), url: url, size: allocatedSize(of: url))
        }
        let addedGroup = SelectionEntry(key: ExampleGroup.added.rawValue, payload: ExampleItem.group(.added), children: handPicked)
        return (groups + [addedGroup]).filter { !$0.children.isEmpty }
    }

    private static func cacheFolders(isVisible: (URL) -> Bool) -> [SelectionEntry<ExampleItem>] {
        let byFolder = Dictionary(grouping: files.filter { $0.group == .caches }) { file in
            root.appending(path: file.path).deletingLastPathComponent()
        }
        return byFolder.keys.sorted { $0.path < $1.path }.filter(isVisible).compactMap { folder in
            let children = (byFolder[folder] ?? []).compactMap { entry(for: $0, isVisible: isVisible) }
            guard !children.isEmpty else { return nil }
            return SelectionEntry(key: folder.path(percentEncoded: false), payload: .item(folder), url: folder, children: children)
        }
    }

    private static func plainFiles(in group: ExampleGroup, isVisible: (URL) -> Bool) -> [SelectionEntry<ExampleItem>] {
        files.filter { $0.group == group }.compactMap { entry(for: $0, isVisible: isVisible) }
    }

    private static func entry(for file: File, isVisible: (URL) -> Bool) -> SelectionEntry<ExampleItem>? {
        let url = root.appending(path: file.path)
        guard isVisible(url) else { return nil }
        return SelectionEntry(
            key: url.path(percentEncoded: false),
            payload: .item(url),
            url: url,
            size: allocatedSize(of: url),
            isLocked: url.lastPathComponent == lockedName
        )
    }

    private static func allocatedSize(of url: URL) -> UInt64 {
        let values = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey])
        return UInt64(values?.totalFileAllocatedSize ?? values?.fileAllocatedSize ?? 0)
    }
}
