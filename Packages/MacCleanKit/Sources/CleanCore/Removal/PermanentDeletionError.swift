import Foundation

public enum PermanentDeletionError: Error, Equatable, Sendable {
    case holdTooShort
    case expired
    case alreadyUsed
    case itemsNotConfirmed
    case ineligible(URL)
}
