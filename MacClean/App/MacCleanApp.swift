import SwiftUI

@main
struct MacCleanApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var services = AppServices()

    var body: some Scene {
        Window("MacClean", id: WindowID.main) {
            RootView()
                .environment(services)
                .appAppearance()
        }
        .defaultSize(width: 980, height: 640)
        .commands {
            SidebarCommands()
            InspectorCommands()
            ChannelCommands()
        }

        MenuBarExtra("MacClean", systemImage: "bubbles.and.sparkles") {
            MenuBarPanel()
                .appAppearance()
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .appAppearance()
        }
    }
}
