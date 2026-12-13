public struct HoldToConfirm: Equatable, Sendable {
    public enum Release: Equatable, Sendable {
        case confirmed(DeletionConfirmation.Gesture)
        case tooShort
        case ignored
    }

    public static let requiredHold = DeletionConfirmation.requiredHold

    public private(set) var pressedAt: ContinuousClock.Instant?
    public private(set) var isConfirmed = false

    public init() {}

    public var isHolding: Bool {
        pressedAt != nil
    }

    public mutating func press(at now: ContinuousClock.Instant) {
        guard pressedAt == nil, !isConfirmed else { return }
        pressedAt = now
    }

    public func progress(at now: ContinuousClock.Instant) -> Double {
        guard let pressedAt else { return isConfirmed ? 1 : 0 }
        return min(1, max(0, (now - pressedAt) / Self.requiredHold))
    }

    public mutating func complete(at now: ContinuousClock.Instant) -> DeletionConfirmation.Gesture? {
        guard let pressedAt, now - pressedAt >= Self.requiredHold else { return nil }
        self.pressedAt = nil
        isConfirmed = true
        return .held(now - pressedAt)
    }

    public mutating func release(at now: ContinuousClock.Instant) -> Release {
        guard pressedAt != nil else { return .ignored }
        if let gesture = complete(at: now) {
            return .confirmed(gesture)
        }
        pressedAt = nil
        return .tooShort
    }

    public mutating func cancel() {
        pressedAt = nil
    }
}
