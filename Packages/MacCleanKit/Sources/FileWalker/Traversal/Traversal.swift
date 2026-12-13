struct Traversal<Token: Sendable> {
    private let options: WalkOptions
    private let rootDevice: Int32
    private(set) var summary = WalkSummary()
    private var pending: [PendingDirectory<Token>] = []
    private var seenHardLinks = Set<FileKey>()
    private var throttle = ProgressThrottle()

    init(options: WalkOptions, root: RootItem) {
        self.options = options
        rootDevice = root.device
        summary.allocatedBytes = root.allocatedSize
    }

    mutating func run(
        root: String,
        token: Token,
        progress: (WalkProgress) -> Void,
        visit: (inout Traversal, DirectoryListing, PendingDirectory<Token>) -> Void,
        failed: (PendingDirectory<Token>) -> Void
    ) async throws {
        pending = [PendingDirectory(path: root, token: token)]
        try await withThrowingTaskGroup(of: ListedDirectory<Token>.self) { group in
            var running = 0
            while running > 0 || !pending.isEmpty {
                try Task.checkCancellation()
                while running < options.maxConcurrency, let next = pending.popLast() {
                    group.addTask(executorPreference: ReadingExecutor.shared) {
                        ListedDirectory(directory: next, listing: DirectoryReader.read(next.path))
                    }
                    running += 1
                }
                guard let listed = try await group.next() else { break }
                running -= 1
                if let listing = listed.listing {
                    summary.directories += 1
                    summary.unreadableEntries += listing.unreadableEntries
                    if listing.wasInterrupted {
                        summary.inaccessibleDirectories += 1
                    }
                    visit(&self, listing, listed.directory)
                } else {
                    summary.inaccessibleDirectories += 1
                    failed(listed.directory)
                }
                if throttle.shouldEmit() {
                    progress(summary.progress(isFinal: false))
                }
            }
        }
        progress(summary.progress(isFinal: true))
    }

    mutating func count(_ entry: RawEntry) -> UInt64? {
        summary.items += 1
        if entry.kind == .file, entry.attributes.linkCount > 1,
           !seenHardLinks.insert(FileKey(device: entry.device, fileID: entry.fileID)).inserted {
            summary.duplicateHardLinks += 1
            return nil
        }
        summary.allocatedBytes &+= entry.attributes.allocatedSize
        return entry.attributes.allocatedSize
    }

    func isPackage(_ entry: RawEntry, named name: ArraySlice<UInt8>) -> Bool {
        entry.kind == .directory && options.isPackage(name)
    }

    mutating func descend(into entry: RawEntry, at path: @autoclosure () -> String, token: Token) -> Bool {
        guard entry.kind == .directory else { return false }
        if options.staysOnDevice && (entry.isMountPoint || entry.device != rootDevice) {
            summary.skippedMountPoints += 1
            return false
        }
        pending.append(PendingDirectory(path: path(), token: token))
        return true
    }
}
