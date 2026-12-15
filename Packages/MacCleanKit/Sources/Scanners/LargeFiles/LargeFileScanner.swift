import FileWalker
import Foundation

public struct LargeFileScan: Sendable {
    public let files: [LargeFile]
    public let summary: WalkSummary
}

public struct LargeFileScanner: Sendable {
    private static let excludedPackageExtensions: Set<String> = ["app", "bundle", "framework", "plugin", "kext"]

    public let root: URL
    public let floorBytes: UInt64
    public let skippedFolders: [URL]

    public init(
        root: URL,
        floorBytes: UInt64 = LargeFileFilter.selectableMinimums[0],
        skippedFolders: [URL] = []
    ) {
        self.root = root
        self.floorBytes = floorBytes
        self.skippedFolders = skippedFolders
    }

    public static func homeScanner(home: URL) -> LargeFileScanner {
        LargeFileScanner(
            root: home,
            skippedFolders: [home.appending(path: "Library", directoryHint: .isDirectory), home.appending(path: ".Trash", directoryHint: .isDirectory)]
        )
    }

    public func scan(progress: @Sendable (WalkProgress) -> Void = { _ in }) async throws -> LargeFileScan {
        let floor = floorBytes
        let walker = FileWalker(options: WalkOptions(packageExtensions: WalkOptions.defaultPackageExtensions))
        let scope = SearchScope(skipsHiddenItems: true, skippedFolderNames: [".Trashes", ".Spotlight-V100", ".fseventsd"], skippedFolders: skippedFolders)
        let search = try await walker.files(under: root, scope: scope, progress: progress) { attributes in
            (attributes.kind == .file || attributes.kind == .directory) && attributes.allocatedSize >= floor
        }
        let files = search.files.compactMap { found -> LargeFile? in
            guard found.isPackage || found.attributes.kind == .file else { return nil }
            let pathExtension = found.url.pathExtension
            if found.isPackage && Self.excludedPackageExtensions.contains(pathExtension.lowercased()) {
                return nil
            }
            return LargeFile(
                url: found.url,
                size: found.attributes.allocatedSize,
                lastUsed: max(found.attributes.accessed, found.attributes.modified),
                kind: found.isPackage ? .other : FileKind.classify(pathExtension: pathExtension),
                isPackage: found.isPackage
            )
        }
        return LargeFileScan(files: files, summary: search.summary)
    }
}
