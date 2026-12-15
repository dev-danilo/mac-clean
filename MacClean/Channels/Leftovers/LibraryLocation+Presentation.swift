import Foundation
import Scanners

extension LibraryLocation {
    var title: LocalizedStringResource {
        switch self {
        case .applicationSupport: "Application Support"
        case .caches: "Caches"
        case .preferences, .preferencesByHost: "Preferences"
        case .containers: "Containers"
        case .groupContainers: "Group Containers"
        case .savedState: "Saved Application State"
        case .logs: "Logs"
        case .httpStorages: "HTTP Storages"
        case .webKit: "WebKit"
        case .cookies: "Cookies"
        case .launchAgents: "Launch Agents"
        case .applicationScripts: "Application Scripts"
        case .plugIns, .systemPlugIns: "Plug-ins and Input Methods"
        case .launchDaemons: "Launch Daemons"
        case .privilegedHelperTools: "Privileged Helper Tools"
        }
    }

    var symbolName: String {
        switch self {
        case .applicationSupport: "folder"
        case .caches: "archivebox"
        case .preferences, .preferencesByHost: "gearshape"
        case .containers: "shippingbox"
        case .groupContainers: "person.2"
        case .savedState: "macwindow"
        case .logs: "doc.text"
        case .httpStorages, .webKit, .cookies: "globe"
        case .launchAgents, .launchDaemons: "power"
        case .applicationScripts: "applescript"
        case .plugIns, .systemPlugIns: "puzzlepiece.extension"
        case .privilegedHelperTools: "lock.shield"
        }
    }
}
