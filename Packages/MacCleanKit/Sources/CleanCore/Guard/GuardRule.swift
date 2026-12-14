struct GuardRule: Sendable {
    enum Scope: Sendable {
        case folder
        case folderAndChildren
        case tree(except: [NormalizedPath])
        case childrenNamed(NameMatcher)
    }

    let target: NormalizedPath
    let scope: Scope
    let reason: GuardReason

    func covers(_ candidate: NormalizedPath) -> Bool {
        switch scope {
        case .folder:
            return candidate.isSameItem(as: target)
        case .folderAndChildren:
            return candidate.isSameItem(as: target) || candidate.parentKey == target.key
        case .tree(let exceptions):
            return candidate.isSameItem(as: target)
                || candidate.isDescendant(of: target) && !exceptions.contains { candidate.isDescendant(of: $0) }
        case .childrenNamed(let matcher):
            return candidate.childKey(below: target).map(matcher.matches) ?? false
        }
    }

    func isTakenAlong(byRemoving candidate: NormalizedPath) -> Bool {
        target.isDescendant(of: candidate)
    }
}
