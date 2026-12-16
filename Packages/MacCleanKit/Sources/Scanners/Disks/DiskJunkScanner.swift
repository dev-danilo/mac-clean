import Darwin
import FileWalker
import Foundation

public struct DiskJunkItem: Hashable, Sendable {
    public enum Kind: Sendable {
        case trash
        case metadata
    }

    public let url: URL
    public let size: UInt64
    public let kind: Kind
}

public struct DiskJunk: Sendable {
    public let items: [DiskJunkItem]
    public let trashNeedsAccess: Bool

    public var totalBytes: UInt64 {
        items.reduce(0) { $0 &+ $1.size }
    }

    public func bytes(of kind: DiskJunkItem.Kind) -> UInt64 {
        items.reduce(0) { $1.kind == kind ? $0 &+ $1.size : $0 }
    }

    public func count(of kind: DiskJunkItem.Kind) -> Int {
        items.count { $0.kind == kind }
    }
}

public struct DiskJunkScanner: Sendable {
    private static let skippedFolders: Set<String> = [
        ".Trashes", ".Spotlight-V100", ".fseventsd", ".DocumentRevisions-V100", ".TemporaryItems"
    ]

    public let root: URL
    private let userID: uid_t
    private let isVisible: @Sendable (URL) -> Bool

    public init(root: URL, userID: uid_t = getuid(), isVisible: @escaping @Sendable (URL) -> Bool = { _ in true }) {
        self.root = root
        self.userID = userID
        self.isVisible = isVisible
    }

    @concurrent
    public func scan() async throws -> DiskJunk {
        let scope = SearchScope(skippedFolderNames: Self.skippedFolders) { name in
            name == ".DS_Store" || name.hasPrefix("._")
        }
        let search = try await FileWalker().files(under: root, scope: scope) { $0.kind == .file }
        var items = search.files
            .filter { isVisible($0.url) }
            .map { DiskJunkItem(url: $0.url, size: $0.attributes.allocatedSize, kind: .metadata) }

        let trash = root.appending(path: ".Trashes/\(userID)", directoryHint: .isDirectory)
        var needsAccess = false
        do {
            let walker = FileWalker()
            for url in try FileManager.default.contentsOfDirectory(at: trash, includingPropertiesForKeys: nil)
            where isVisible(url) {
                try Task.checkCancellation()
                let size = (try? await walker.measure(url).allocatedBytes) ?? 0
                items.append(DiskJunkItem(url: url, size: size, kind: .trash))
            }
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
        } catch let error as CocoaError where error.code == .fileReadNoPermission {
            needsAccess = true
        }
        return DiskJunk(items: items, trashNeedsAccess: needsAccess)
    }
}
