import Foundation

public struct RemovalPolicy: Sendable {
    public let pathGuard: PathGuard
    public let protectedItems: ProtectedItemsStore

    public init(pathGuard: PathGuard, protectedItems: ProtectedItemsStore) {
        self.pathGuard = pathGuard
        self.protectedItems = protectedItems
    }

    public func verdict(for url: URL) -> GuardVerdict {
        let verdict = pathGuard.verdict(for: url)
        guard case .allowed(let location) = verdict else { return verdict }
        if let path = NormalizedPath(resolving: location), protectedItems.touches(path) {
            return .refused(.protectedByUser)
        }
        return verdict
    }
}
