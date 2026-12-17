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
        switch kind {
        case .fullDiskAccess: open("x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
        case .finderAutomation: open("x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
        case .notifications: open("x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        case .loginItem: SMAppService.openSystemSettingsLoginItems()
        }
    }

    private static func open(_ address: String) {
        guard let url = URL(string: address) else { return }
        NSWorkspace.shared.open(url)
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
        let status = withExtendedLifetime(finder) {
            finder.aeDesc.map { AEDeterminePermissionToAutomateTarget($0, typeWildCard, typeWildCard, false) }
        }
        return switch status {
        case noErr: .granted
        case OSStatus(errAEEventNotPermitted): .denied
        case OSStatus(errAEEventWouldRequireUserConsent): .notAsked
        default: .unknown
        }
    }
}
