import AppKit

enum ActivationPolicy {
    static func showInDock() {
        NSApp.setActivationPolicy(.regular)
    }

    static var showsMenuBarAgent: Bool {
        UserDefaults.standard.bool(forKey: PreferenceKey.showsMenuBarAgent)
    }

    static func hideFromDockIfAgentShown() {
        guard showsMenuBarAgent else { return }
        hideFromDock()
    }

    private static func hideFromDock() {
        NSApp.setActivationPolicy(.accessory)
    }
}
