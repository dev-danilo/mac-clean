import FileWalker
import Foundation

struct CandidateCollector: Sendable {
    private static let dependencyFolders: Set<String> = ["node_modules", "Pods", "venv", "site-packages", "__pypackages__"]
    private static let packageExtensions = WalkOptions.defaultPackageExtensions.union([
        "aplibrary", "band", "fcpbundle", "imovielibrary", "key", "logicx", "numbers", "pages", "playground", "rtfd",
        "sparsebundle", "theater", "xcodeproj", "xcworkspace"
    ])

    private static let trashFolders: Set<String> = [".Trash", ".Trashes"]

    let roots: [URL]
    let includesDependencies: Bool
    let isVisible: @Sendable (URL) -> Bool

    @concurrent
    func files(atLeast floor: UInt64, matching accepts: @Sendable (URL) -> Bool = { _ in true }) async throws -> [CandidateFile] {
        let walker = FileWalker(options: WalkOptions(packageExtensions: Self.packageExtensions))
        let scope = SearchScope(
            skipsHiddenItems: true,
            skippedFolderNames: includesDependencies ? [] : Self.dependencyFolders
        )
        var seen = Set<FileKey>()
        var found: [CandidateFile] = []
        var packaged: [URL: Bool] = [:]
        for root in roots {
            guard (try? root.checkResourceIsReachable()) == true else { continue }
            let start = root.resolvingSymlinksInPath()
            guard Self.trashFolders.isDisjoint(with: start.pathComponents) else { continue }
            let search = try await walker.files(under: start, scope: scope) { $0.kind == .file && $0.logicalSize >= floor }
            for file in search.files where !file.isPackage && accepts(file.url) {
                try Task.checkCancellation()
                guard let candidate = CandidateFile(url: file.url),
                      seen.insert(FileKey(device: candidate.device, inode: candidate.inode)).inserted,
                      !Self.isInPackage(candidate.url, below: start, known: &packaged),
                      isVisible(candidate.url)
                else { continue }
                found.append(candidate)
            }
        }
        return found
    }

    private static func isInPackage(_ file: URL, below root: URL, known: inout [URL: Bool]) -> Bool {
        var folder = file.deletingLastPathComponent()
        while folder.pathComponents.count > root.pathComponents.count {
            let isPackage = known[folder] ?? ((try? folder.resourceValues(forKeys: [.isPackageKey]))?.isPackage ?? false)
            known[folder] = isPackage
            if isPackage { return true }
            folder.deleteLastPathComponent()
        }
        return false
    }

    private struct FileKey: Hashable {
        let device: Int32
        let inode: UInt64
    }
}
