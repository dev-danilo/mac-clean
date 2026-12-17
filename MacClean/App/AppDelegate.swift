import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let mainWindow = MainWindowController()
    let menuBar = MenuBarModel()

    func applicationWillFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [PreferenceKey.soundsEnabled: true])
        AppTheme.stored.apply()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Self.wasLaunchedAtLogin {
            ActivationPolicy.hideFromDock()
        } else {
            mainWindow.show()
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
