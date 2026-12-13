import Foundation
import Synchronization

public final class DeletionConfirmation: Sendable {
    public enum Gesture: Equatable, Sendable {
        case held(Duration)
        case confirmedInAccessibleDialog
    }

    public static let requiredHold = Duration.milliseconds(1500)
    public static let lifetime = Duration.seconds(120)

    private let itemPaths: Set<String>
    private let gesture: Gesture
    private let issuedAt: ContinuousClock.Instant
    private let redeemed = Mutex(false)

    public convenience init(items: [URL], gesture: Gesture) {
        self.init(items: items, gesture: gesture, issuedAt: .now)
    }

    init(items: [URL], gesture: Gesture, issuedAt: ContinuousClock.Instant) {
        itemPaths = Set(items.map(Self.key))
        self.gesture = gesture
        self.issuedAt = issuedAt
    }

    func redeem(for urls: [URL], now: ContinuousClock.Instant = .now) throws(PermanentDeletionError) {
        if case .held(let duration) = gesture, duration < Self.requiredHold {
            throw .holdTooShort
        }
        guard now - issuedAt <= Self.lifetime else { throw .expired }
        guard urls.allSatisfy({ itemPaths.contains(Self.key($0)) }) else { throw .itemsNotConfirmed }
        let alreadyRedeemed = redeemed.withLock { used in
            defer { used = true }
            return used
        }
        guard !alreadyRedeemed else { throw .alreadyUsed }
    }

    private static func key(_ url: URL) -> String {
        let path = url.standardizedFileURL.path(percentEncoded: false)
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
