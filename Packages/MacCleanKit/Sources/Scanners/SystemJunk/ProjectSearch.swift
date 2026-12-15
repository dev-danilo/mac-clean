import Foundation

struct ProjectSearch {
    private static let rootNames: Set<String> = [
        "developer", "projects", "code", "src", "dev", "repos", "git", "github", "www", "workspace", "sites", "work"
    ]
    private static let artifactMarkers: [String: Set<String>] = [
        "node_modules": ["package.json"],
        ".next": ["package.json"],
        "dist": ["package.json"],
        "build": ["package.json", "build.gradle", "build.gradle.kts", "settings.gradle", "cmakelists.txt", "pyproject.toml", "setup.py"],
        "target": ["cargo.toml", "pom.xml"],
        "pods": ["podfile"]
    ]
    private static let skippedFolders: Set<String> = [".git", "vendor", "library"]
    private static let maxDepth = 4
    private static let idleDays = 30

    let home: URL
    let now: Date

    func artifacts() -> [JunkCandidate] {
        let roots = FolderListing.folders(in: home).filter { Self.rootNames.contains($0.nameKey) }
        var found: [JunkCandidate] = []
        var pending = roots.map { ($0.url, 1) }
        while let (folder, depth) = pending.popLast(), !Task.isCancelled {
            let items = FolderListing.items(in: folder)
            found += artifacts(in: folder, items: items)
            guard depth < Self.maxDepth else { continue }
            for item in items where item.isDirectory && !item.isSymbolicLink && !Self.isSkipped(item) {
                pending.append((item.url, depth + 1))
            }
        }
        return found
    }

    private func artifacts(in project: URL, items: [ListedItem]) -> [JunkCandidate] {
        let names = Set(items.map(\.nameKey))
        let artifacts = items.filter { item in
            item.isDirectory && !item.isSymbolicLink && (Self.artifactMarkers[item.nameKey].map { !$0.isDisjoint(with: names) } ?? false)
        }
        guard !artifacts.isEmpty, let idle = idleDays(of: project, items: items), idle > Self.idleDays else { return [] }
        return artifacts.map { item in
            JunkCandidate(url: item.url, isChecked: false, detail: .idleProject(name: project.lastPathComponent, days: idle))
        }
    }

    private func idleDays(of project: URL, items: [ListedItem]) -> Int? {
        let ownDates = items
            .filter { Self.artifactMarkers[$0.nameKey] == nil && $0.name != ".DS_Store" }
            .compactMap(\.modified)
        let gitDates = ["index", "HEAD", "logs/HEAD"].compactMap { FolderListing.modificationDate(of: project.appending(path: ".git/\($0)")) }
        guard let latest = (ownDates + gitDates).max() else { return nil }
        return Int(now.timeIntervalSince(latest) / 86_400)
    }

    private static func isSkipped(_ item: ListedItem) -> Bool {
        item.name.hasPrefix(".") || artifactMarkers[item.nameKey] != nil || skippedFolders.contains(item.nameKey)
            || item.fileExtension == "app" || item.fileExtension == "xcodeproj" || item.fileExtension == "xcworkspace"
    }
}
