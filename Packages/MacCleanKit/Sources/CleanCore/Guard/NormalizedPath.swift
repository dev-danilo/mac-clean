import Foundation

struct NormalizedPath: Sendable {
    let path: String
    let key: String

    init(_ path: String) {
        self.path = path
        key = Self.foldedKey(path)
    }

    static func foldedKey(_ text: some StringProtocol) -> String {
        String(text).precomposedStringWithCanonicalMapping.folding(options: .caseInsensitive, locale: nil)
    }

    init?(resolving url: URL) {
        guard let item = PathNormalizer.normalize(url) else { return nil }
        self = item.location
    }

    var url: URL {
        URL(filePath: path)
    }

    static func components(of path: String) -> [String] {
        path.utf8.split(separator: slash).map { String(decoding: $0, as: UTF8.self) }
    }

    private static let slash = UInt8(ascii: "/")

    var parentKey: String {
        guard key != "/", let index = key.utf8.lastIndex(of: Self.slash) else { return key }
        return index == key.utf8.startIndex ? "/" : String(decoding: key.utf8[..<index], as: UTF8.self)
    }

    var nameKeys: [String] {
        Self.components(of: key)
    }

    func childKey(below ancestor: NormalizedPath) -> String? {
        guard isDescendant(of: ancestor) else { return nil }
        let rest = key.utf8.dropFirst(ancestor.key == "/" ? 1 : ancestor.key.utf8.count + 1)
        return rest.split(separator: Self.slash, maxSplits: 1).first.map { String(decoding: $0, as: UTF8.self) }
    }

    func isDescendant(of other: NormalizedPath) -> Bool {
        other.key == "/" ? key != "/" : key.utf8.starts(with: (other.key + "/").utf8)
    }

    func isSameItem(as other: NormalizedPath) -> Bool {
        key == other.key
    }
}
