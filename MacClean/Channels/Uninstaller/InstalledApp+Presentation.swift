import Foundation
import Scanners

extension InstalledApp.Origin {
    var title: LocalizedStringResource {
        switch self {
        case .appStore: "From the App Store"
        case .installer: "Installed by an installer"
        case .dragged: "Copied to the Applications folder"
        }
    }
}
