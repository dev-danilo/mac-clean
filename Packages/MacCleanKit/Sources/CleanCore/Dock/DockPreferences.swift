import Foundation

protocol DockPreferences: Sendable {
    func tiles() -> [[String: Any]]?
    func setTiles(_ tiles: [[String: Any]]) -> Bool
    func snapshot() -> [String: Any]
}

struct SystemDockPreferences: DockPreferences {
    private static let domain = "com.apple.dock"
    private static let key = "persistent-apps"

    func tiles() -> [[String: Any]]? {
        CFPreferencesAppSynchronize(Self.domain as CFString)
        return CFPreferencesCopyAppValue(Self.key as CFString, Self.domain as CFString) as? [[String: Any]]
    }

    func setTiles(_ tiles: [[String: Any]]) -> Bool {
        CFPreferencesSetAppValue(Self.key as CFString, tiles as CFArray, Self.domain as CFString)
        return CFPreferencesAppSynchronize(Self.domain as CFString)
    }

    func snapshot() -> [String: Any] {
        let keys = CFPreferencesCopyKeyList(Self.domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? [String] ?? []
        let values = CFPreferencesCopyMultiple(keys as CFArray, Self.domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return values as? [String: Any] ?? [:]
    }
}
