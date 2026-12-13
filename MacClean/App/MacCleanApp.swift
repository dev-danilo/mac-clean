import SwiftUI

@main
struct MacCleanApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("MacClean", id: WindowID.main) {
            RootView()
        }
        .defaultSize(width: 980, height: 640)
        .commands {
            SidebarCommands()
            ChannelCommands()
        }

        MenuBarExtra("MacClean", systemImage: "bubbles.and.sparkles") {
            MenuBarPanel()
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
        }
    }
}
