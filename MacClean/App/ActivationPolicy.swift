import AppKit

enum ActivationPolicy {
    static func showInDock() {
        NSApp.setActivationPolicy(.regular)
    }

    static func hideFromDock() {
        NSApp.setActivationPolicy(.accessory)
    }
}
