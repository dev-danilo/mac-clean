import CleanCore
import Foundation

extension RemovalOutcome {
    var explanation: LocalizedStringResource? {
        switch self {
        case .removed: nil
        case .refused(let reason): reason.explanation
        case .failed(let message): "Failed: \(message)"
        case .cancelled: "Stopped before its turn"
        }
    }
}
