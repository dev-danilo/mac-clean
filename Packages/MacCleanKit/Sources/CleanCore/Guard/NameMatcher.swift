struct NameMatcher: Sendable {
    private let names: Set<String>
    private let prefixes: [String]
    private let fragments: [String]

    init(names: [String], prefixes: [String], fragments: [String]) {
        self.names = Set(names.map(NormalizedPath.foldedKey))
        self.prefixes = prefixes.map(NormalizedPath.foldedKey)
        self.fragments = fragments.map(NormalizedPath.foldedKey)
    }

    func matches(_ name: String) -> Bool {
        names.contains(name)
            || prefixes.contains { name.utf8.starts(with: $0.utf8) } && fragments.contains { name.contains($0) }
    }
}
