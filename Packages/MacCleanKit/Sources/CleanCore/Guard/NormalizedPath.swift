import Foundation

struct NormalizedPath: Sendable {
    let path: String
    let key: String

    init(_ path: String) {
        self.path = path
        key = path.precomposedStringWithCanonicalMapping.lowercased()
    }

    init?(resolving url: URL) {
        guard let item = PathNormalizer.normalize(url) else { return nil }
        self = item.location
    }

    var url: URL {
        URL(filePath: path)
    }

    var parentKey: String {
        guard key != "/", let slash = key.lastIndex(of: "/") else { return key }
        return slash == key.startIndex ? "/" : String(key[..<slash])
    }

    var nameKeys: [Substring] {
        key.split(separator: "/")
    }

    func isDescendant(of other: NormalizedPath) -> Bool {
        other.key == "/" ? key != "/" : key.hasPrefix(other.key + "/")
    }

    func isSameItem(as other: NormalizedPath) -> Bool {
        key == other.key
    }
}
