import CleanCore
import AppKit
import CoreServices
import ServiceManagement

enum Permissions {
    static func current() async -> [PermissionKind: PermissionState] {
        let notifications: PermissionState = if await AlertCenter.shared.isDenied() {
            .denied
        } else if await AlertCenter.shared.isUndetermined() {
            .notAsked
        } else {
            .granted
        }
        return [
            .fullDiskAccess: FullDiskAccess.isMissing ? .denied : .granted,
            .finderAutomation: await finderAutomation(),
            .notifications: notifications,
            .loginItem: loginItem
        ]
    }

    static func openSettings(for kind: PermissionKind) {
        let address = switch kind {
        case .fullDiskAccess: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
        case .finderAutomation: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
        case .notifications: "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
        case .loginItem: ""
        }
        if kind == .loginItem {
            SMAppService.openSystemSettingsLoginItems()
        } else if let url = URL(string: address) {
            NSWorkspace.shared.open(url)
        }
    }

    private static var loginItem: PermissionState {
        switch SMAppService.mainApp.status {
        case .enabled: .granted
        case .requiresApproval: .denied
        case .notRegistered, .notFound: .notAsked
        default: .unknown
        }
    }

    @concurrent
    private nonisolated static func finderAutomation() async -> PermissionState {
        let finder = NSAppleEventDescriptor(bundleIdentifier: "com.apple.finder")
        guard let target = finder.aeDesc else { return .unknown }
        return switch AEDeterminePermissionToAutomateTarget(target, typeWildCard, typeWildCard, false) {
        case noErr: .granted
        case OSStatus(errAEEventNotPermitted): .denied
        case OSStatus(errAEEventWouldRequireUserConsent): .notAsked
        default: .unknown
        }
    }
}
