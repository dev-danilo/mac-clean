import CleanCore
import Foundation

extension PermanentDeletionError {
    var explanation: LocalizedStringResource {
        switch self {
        case .holdTooShort:
            "The button was released before the bar filled up."
        case .expired:
            "The confirmation expired. Confirm again."
        case .alreadyUsed:
            "This confirmation was already used. Confirm again."
        case .itemsNotConfirmed:
            "Some items were not part of the confirmation."
        case .ineligible(let url):
            "“\(url.lastPathComponent)” can't be deleted permanently. Only items in the Trash or on an external disk can."
        }
    }
}
