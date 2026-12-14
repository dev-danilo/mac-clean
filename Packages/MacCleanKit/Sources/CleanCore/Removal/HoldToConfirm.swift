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

    public mutating func press() {
        press(at: .now)
    }

    public mutating func complete() -> DeletionConfirmation.Gesture? {
        complete(at: .now)
    }

    public mutating func release() -> Release {
        release(at: .now)
    }

    mutating func press(at now: ContinuousClock.Instant) {
        guard pressedAt == nil, !isConfirmed else { return }
        pressedAt = now
    }

    mutating func complete(at now: ContinuousClock.Instant) -> DeletionConfirmation.Gesture? {
        guard let pressedAt, now - pressedAt >= Self.requiredHold else { return nil }
        self.pressedAt = nil
        isConfirmed = true
        return .held(now - pressedAt)
    }

    mutating func release(at now: ContinuousClock.Instant) -> Release {
        guard pressedAt != nil else { return .ignored }
        if let gesture = complete(at: now) {
            return .confirmed(gesture)
        }
        pressedAt = nil
        return .tooShort
    }

    public mutating func confirmInAccessibleDialog() -> DeletionConfirmation.Gesture? {
        guard !isConfirmed else { return nil }
        pressedAt = nil
        isConfirmed = true
        return .confirmedInAccessibleDialog
    }

    public mutating func cancel() {
        pressedAt = nil
    }
}
