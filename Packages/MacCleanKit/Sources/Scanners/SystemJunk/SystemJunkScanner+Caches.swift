import Foundation

extension SystemJunkScanner {
    private static let xcodeIdentifier = "com.apple.dt.Xcode"

    func appCaches() -> [JunkCandidate] {
        FolderListing.items(in: locations.caches).filter { !$0.isSymbolicLink }.map { item in
            let owner = context.openApps.owner(ofItemNamed: item.name)
            return JunkCandidate(url: item.url, isChecked: owner == nil, detail: owner.map { .ownerIsOpen($0.displayName) })
        }
    }

    func xcode() -> [JunkCandidate] {
        let xcodeOpen = context.openApps.app(withBundleIdentifier: Self.xcodeIdentifier)
        let derivedData = children(of: locations.derivedData, checked: xcodeOpen == nil).map { candidate in
            var candidate = candidate
            candidate.detail = xcodeOpen.map { .ownerIsOpen($0.displayName) }
            return candidate
        }
        let deviceSupport = FolderListing.folders(in: locations.xcode)
            .filter { $0.nameKey.hasSuffix("devicesupport") }
            .flatMap { children(of: $0.url, checked: true) }
        return derivedData + deviceSupport + children(of: locations.coreSimulatorCaches, checked: true)
    }

    func developerCaches() -> [JunkCandidate] {
        locations.developerCaches.filter(FolderListing.exists).map { JunkCandidate(url: $0, isChecked: true) }
    }

    func userCache() -> [JunkCandidate] {
        children(of: locations.userCache, checked: false, excluding: ["huggingface"])
    }

    func aiAppCaches() -> [JunkCandidate] {
        locations.aiAppCaches.flatMap { app in
            let owner = context.openApps.app(withBundleIdentifier: app.bundleIdentifier)
            return app.caches
                .map { app.folder.appending(path: $0, directoryHint: .isDirectory) }
                .filter(FolderListing.exists)
                .map { JunkCandidate(url: $0, isChecked: owner == nil, detail: owner.map { .ownerIsOpen($0.displayName) }) }
        }
    }

    func oldAIVersions() -> [JunkCandidate] {
        locations.versionedTools.flatMap { tool -> [JunkCandidate] in
            guard let current = Self.currentVersion(of: tool) else { return [] }
            return FolderListing.items(in: tool.versions)
                .filter { !$0.isSymbolicLink && $0.nameKey != current && $0.name != ".DS_Store" }
                .map { item in
                    let inUse = context.processes.hasExecutable(inside: item.url)
                    return JunkCandidate(url: item.url, isChecked: !inUse, detail: inUse ? .versionInUse : nil)
                }
        }
    }

    private static func currentVersion(of tool: JunkLocations.VersionedTool) -> String? {
        guard let launcher = realPath(tool.launcher), let versions = realPath(tool.versions) else { return nil }
        let prefix = versions.lowercased() + "/"
        let target = launcher.lowercased()
        guard target.hasPrefix(prefix) else { return nil }
        return target.dropFirst(prefix.count).split(separator: "/").first.map(String.init)
    }

    static func realPath(_ url: URL) -> String? {
        guard let resolved = realpath(url.path(percentEncoded: false), nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }
}
