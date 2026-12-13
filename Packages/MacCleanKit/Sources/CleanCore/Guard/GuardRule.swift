struct GuardRule: Sendable {
    enum Scope: Sendable {
        case folder
        case folderAndChildren
        case tree(except: [NormalizedPath])
    }

    let target: NormalizedPath
    let scope: Scope
    let reason: GuardReason

    func covers(_ candidate: NormalizedPath) -> Bool {
        if candidate.isSameItem(as: target) {
            return true
        }
        switch scope {
        case .folder:
            return false
        case .folderAndChildren:
            return candidate.parentKey == target.key
        case .tree(let exceptions):
            return candidate.isDescendant(of: target) && !exceptions.contains { candidate.isDescendant(of: $0) }
        }
    }

    func wouldBeTakenWith(_ candidate: NormalizedPath) -> Bool {
        target.isDescendant(of: candidate)
    }
}
