import FileWalker
import Foundation

struct CandidateCollector: Sendable {
    private static let dependencyFolders: Set<String> = ["node_modules", "Pods", "venv", "site-packages", "__pypackages__"]
    private static let packageExtensions = WalkOptions.defaultPackageExtensions.union([
        "aplibrary", "band", "fcpbundle", "imovielibrary", "key", "logicx", "numbers", "pages", "playground", "rtfd",
        "sparsebundle", "theater", "xcodeproj", "xcworkspace"
    ])

    let roots: [URL]
    let includesDependencies: Bool
    let isVisible: @Sendable (URL) -> Bool

    @concurrent
    func files(matching accepts: @Sendable (URL, UInt64) -> Bool) async throws -> [CandidateFile] {
        let walker = FileWalker(options: WalkOptions(packageExtensions: Self.packageExtensions))
        let scope = SearchScope(
            skipsHiddenItems: true,
            skippedFolderNames: includesDependencies ? [] : Self.dependencyFolders
        )
        var seen = Set<FileKey>()
        var found: [CandidateFile] = []
        for root in roots {
            guard (try? root.checkResourceIsReachable()) == true else { continue }
            let search = try await walker.files(under: root.resolvingSymlinksInPath(), scope: scope) { $0.kind == .file }
            for file in search.files where !file.isPackage && accepts(file.url, file.attributes.logicalSize) {
                try Task.checkCancellation()
                guard let candidate = CandidateFile(url: file.url),
                      seen.insert(FileKey(device: candidate.device, inode: candidate.inode)).inserted,
                      isVisible(candidate.url)
                else { continue }
                found.append(candidate)
            }
        }
        return found
    }

    private struct FileKey: Hashable {
        let device: Int32
        let inode: UInt64
    }
}
