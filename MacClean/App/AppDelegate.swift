import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let mainWindow = MainWindowController()
    let menuBar = MenuBarModel()
    let onboarding = OnboardingWindowController()
    private(set) lazy var background = BackgroundAgent(window: mainWindow, menuBar: menuBar)

    func applicationWillFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: ScheduleSettings.defaults)
        UserDefaults.standard.register(defaults: [PreferenceKey.soundsEnabled: true, PreferenceKey.showsMenuBarAgent: true])
        AppTheme.stored.apply()
        AlertCenter.shared.open = { [mainWindow] destination in mainWindow.show(destination) }
        AlertCenter.shared.activate()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Self.wasLaunchedAtLogin {
            ActivationPolicy.hideFromDockIfAgentShown()
        } else {
            mainWindow.show()
            onboarding.showIfNeeded()
        }
        background.start()
        NotificationCenter.default.addObserver(self, selector: #selector(windowClosed), name: NSWindow.willCloseNotification, object: nil)
    }

    @objc private func windowClosed(_ notification: Notification) {
        let closing = notification.object as? NSWindow
        Task {
            let hasWindow = NSApp.windows.contains { $0 !== closing && $0.isVisible && $0.canBecomeMain }
            guard !hasWindow, !mainWindow.isOpen else { return }
            ActivationPolicy.hideFromDockIfAgentShown()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        mainWindow.show()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private static var wasLaunchedAtLogin: Bool {
        NSAppleEventManager.shared().currentAppleEvent?
            .paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }
}
