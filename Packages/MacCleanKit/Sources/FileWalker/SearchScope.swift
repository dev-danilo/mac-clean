import Foundation

public struct SearchScope: Sendable {
    public static let everything = SearchScope()

    public let skipsHiddenItems: Bool
    public let skippedFolderNames: Set<String>
    let skippedFolderPaths: Set<String>

    public init(skipsHiddenItems: Bool = false, skippedFolderNames: Set<String> = [], skippedFolders: [URL] = []) {
        self.skipsHiddenItems = skipsHiddenItems
        self.skippedFolderNames = skippedFolderNames
        skippedFolderPaths = Set(skippedFolders.map { url in
            let path = url.path(percentEncoded: false)
            return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
        })
    }

    func skips(_ entry: RawEntry, named name: ArraySlice<UInt8>, at path: @autoclosure () -> String) -> Bool {
        if skipsHiddenItems && (name.first == UInt8(ascii: ".") || entry.attributes.hasHiddenFlag) {
            return true
        }
        guard entry.kind == .directory, !skippedFolderNames.isEmpty || !skippedFolderPaths.isEmpty else { return false }
        return skippedFolderNames.contains(String(decoding: name, as: UTF8.self)) || skippedFolderPaths.contains(path())
    }
}
