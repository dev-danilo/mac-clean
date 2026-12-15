import CleanCore
import Foundation

extension RemovalOutcome {
    var explanation: LocalizedStringResource? {
        switch self {
        case .removed: nil
        case .refused(let reason): reason.explanation
        case .failed(let message): "Failed: \(message)"
        case .cancelled: "Stopped before its turn"
        case .interrupted: "Stopped while it ran. It may already be in the Trash."
        case .missingDeveloperTools: "Needs the Command Line Tools or Xcode"
        case .changedSinceScan: "It changed after the scan and was left alone"
        }
    }
}
