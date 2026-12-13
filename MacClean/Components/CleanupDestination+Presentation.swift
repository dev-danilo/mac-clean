import CleanCore
import Foundation

extension CleanupPlan.Destination {
    var title: LocalizedStringResource {
        switch self {
        case .trash: "Trash"
        case .permanent: "Deleted permanently"
        }
    }

    var note: LocalizedStringResource {
        switch self {
        case .trash: "Goes to the Trash. You review it before emptying the Trash."
        case .permanent: "Deleted for good. It doesn't go to the Trash."
        }
    }
}
