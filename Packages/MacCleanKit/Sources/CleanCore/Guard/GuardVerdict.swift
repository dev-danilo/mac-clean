import Foundation

public enum GuardVerdict: Equatable, Sendable {
    case allowed(URL)
    case refused(GuardReason)

    public var isAllowed: Bool {
        if case .allowed = self { true } else { false }
    }

    public var refusalReason: GuardReason? {
        if case .refused(let reason) = self { reason } else { nil }
    }
}
