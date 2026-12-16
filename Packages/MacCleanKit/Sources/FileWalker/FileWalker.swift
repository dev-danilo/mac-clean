import Foundation

public struct FileWalker: Sendable {
    public let options: WalkOptions

    public init(options: WalkOptions = WalkOptions()) {
        self.options = options
    }

    @concurrent
    public func measure(_ root: URL, progress: @Sendable (WalkProgress) -> Void = { _ in }) async throws -> WalkSummary {
        let item = try RootItem(path: root.path(percentEncoded: false))
        var traversal = Traversal<Void>(options: options, root: item)
        guard item.isDirectory else {
            return WalkSummary(singleItemOf: item.allocatedSize)
        }
        try await traversal.run(root: item.path, token: (), progress: progress) { traversal, listing, directory in
            for entry in listing.entries {
                _ = traversal.count(entry)
                _ = traversal.descend(into: entry, at: listing.path(of: entry, in: directory.path), token: ())
            }
        } failed: { _ in }
        return traversal.summary
    }

    @concurrent
    public func files(
        under root: URL,
        scope: SearchScope = .everything,
        progress: @Sendable (WalkProgress) -> Void = { _ in },
        matching predicate: @Sendable (EntryAttributes) -> Bool
    ) async throws -> FileSearch {
        let item = try RootItem(path: root.path(percentEncoded: false)).directory()
        var collector = FileCollector()
        var traversal = Traversal<Int?>(options: options, root: item)
        try await traversal.run(root: item.path, token: nil, progress: progress) { traversal, listing, directory in
            for entry in listing.entries {
                let name = listing.nameBytes(of: entry)
                if let package = directory.token {
                    collector.add(traversal.count(entry) ?? 0, toPackage: package)
                    _ = traversal.descend(into: entry, at: listing.path(of: entry, in: directory.path), token: package)
                    continue
                }
                let path = listing.path(of: entry, in: directory.path)
                if scope.skips(entry, named: name, at: path) {
                    continue
                }
                guard let size = traversal.count(entry) else { continue }
                if traversal.isPackage(entry, named: name) {
                    let package = collector.startPackage(at: path, attributes: entry.attributes, size: size)
                    _ = traversal.descend(into: entry, at: path, token: package)
                    continue
                }
                if predicate(entry.attributes), scope.keeps(named: name) {
                    collector.add(path: path, attributes: entry.attributes)
                }
                _ = traversal.descend(into: entry, at: path, token: nil)
            }
        } failed: { _ in }
        return FileSearch(files: collector.finish(matching: predicate), summary: traversal.summary)
    }

    @concurrent
    public func spaceTree(
        of root: URL,
        progress: @Sendable (WalkProgress) -> Void = { _ in },
        focus: @Sendable () -> [String] = { [] },
        partial: (@Sendable (SpaceMap) -> Void)? = nil
    ) async throws -> SpaceTree {
        let item = try RootItem(path: root.path(percentEncoded: false)).directory()
        let builder = SpaceTreeBuilder(rootName: root.lastPathComponent, rootSize: item.allocatedSize)
        var traversal = Traversal<SpaceTreeBuilder.Token>(options: options, root: item)
        var throttle = ProgressThrottle(interval: .milliseconds(500))
        try await traversal.run(root: item.path, token: .root, progress: progress) { traversal, listing, directory in
            builder.add(listing, of: directory, traversal: &traversal)
            if let partial, throttle.shouldEmit() {
                partial(builder.tree(rootURL: root, summary: traversal.summary).map(at: focus()))
            }
        } failed: { directory in
            builder.markInaccessible(directory.token)
        }
        return builder.tree(rootURL: root, summary: traversal.summary)
    }
}
