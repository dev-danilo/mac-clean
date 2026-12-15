import Foundation

public struct RemovalPolicy: Sendable {
    let pathGuard: PathGuard
    let protectedItems: ProtectedItemsStore

    public init(pathGuard: PathGuard, protectedItems: ProtectedItemsStore) {
        self.pathGuard = pathGuard
        self.protectedItems = protectedItems
    }

    public func verdict(for url: URL) -> GuardVerdict {
        guard let item = PathNormalizer.normalize(url) else { return .refused(.invalidPath) }
        let verdict = pathGuard.verdict(for: item)
        guard verdict.isAllowed else { return verdict }
        if protectedItems.touches(item.location) || item.linkTarget.map(protectedItems.touches) == true {
            return .refused(.protectedByUser)
        }
        return verdict
    }

    public func screen(_ url: URL) -> GuardReason? {
        guard let item = PathNormalizer.normalize(url) else { return .invalidPath }
        if let reason = pathGuard.ruleRefusal(for: item) {
            return reason
        }
        if protectedItems.touches(item.location) || item.linkTarget.map(protectedItems.touches) == true {
            return .protectedByUser
        }
        return nil
    }
}
