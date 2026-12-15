import Foundation

struct WorktreeFinder {
    let locations: JunkLocations

    func worktrees() -> [URL] {
        var seen = Set<String>()
        return (claudeWorktrees() + toolWorktrees()).filter { url in
            Self.isLinkedWorktree(url) && seen.insert(url.path(percentEncoded: false).lowercased()).inserted
        }
    }

    private func claudeWorktrees() -> [URL] {
        guard
            let data = try? Data(contentsOf: locations.claudeConfiguration),
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let projects = root["projects"] as? [String: Any]
        else { return [] }
        return projects.keys.sorted().filter { $0.hasPrefix("/") }.flatMap { path in
            FolderListing.folders(in: URL(filePath: path, directoryHint: .isDirectory).appending(path: ".claude/worktrees")).map(\.url)
        }
    }

    private func toolWorktrees() -> [URL] {
        locations.worktreeFolders.flatMap { folder in
            FolderListing.folders(in: folder).flatMap { group in
                Self.isLinkedWorktree(group.url) ? [group.url] : FolderListing.folders(in: group.url).map(\.url)
            }
        }
    }

    static func isLinkedWorktree(_ url: URL) -> Bool {
        let values = try? url.appending(path: ".git").resourceValues(forKeys: [.isRegularFileKey])
        return values?.isRegularFile == true
    }
}
