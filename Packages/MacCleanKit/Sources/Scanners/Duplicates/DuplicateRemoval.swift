import Foundation

public struct DuplicateRemoval: Sendable {
    public private(set) var victims: [URL] = []
    public private(set) var changed = 0
    private let originals: [URL: [CandidateFile]]

    public init(groups: [[CandidateFile]], chosen: Set<URL>) {
        originals = Dictionary(
            groups.flatMap { group in group.dropFirst().map { ($0.url, [group[0], $0]) } },
            uniquingKeysWith: { first, _ in first }
        )
        for group in groups {
            guard let kept = group.first else { continue }
            let marked = group.dropFirst().filter { chosen.contains($0.url) }
            guard !marked.isEmpty else { continue }
            guard kept.isUnchanged else {
                changed += marked.count
                continue
            }
            for file in marked {
                if file.isUnchanged {
                    victims.append(file.url)
                } else {
                    changed += 1
                }
            }
        }
    }

    public func stillApplies(to url: URL) -> Bool {
        originals[url]?.allSatisfy(\.isUnchanged) == true
    }
}
