import CleanCore
import SwiftUI

extension ChannelGroup {
    var title: LocalizedStringResource {
        switch self {
        case .overview: "Overview"
        case .cleanup: "Cleanup"
        case .applications: "Applications"
        case .system: "System"
        }
    }
}
