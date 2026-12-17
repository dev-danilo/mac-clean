import SwiftUI
import SystemTools

@main
struct MacCleanApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarPanel(window: appDelegate.mainWindow, model: appDelegate.menuBar)
                .appAppearance()
        } label: {
            MenuBarIcon(model: appDelegate.menuBar)
        }
        .menuBarExtraStyle(.window)
        .commands {
            SidebarCommands()
            InspectorCommands()
            ChannelCommands(window: appDelegate.mainWindow)
        }

        Settings {
            SettingsView()
                .appAppearance()
        }
    }
}

private struct MenuBarIcon: View {
    let model: MenuBarModel

    var body: some View {
        Image(systemName: model.keepAwake.isActive ? "cup.and.saucer.fill" : "bubbles.and.sparkles")
            .accessibilityLabel(Text(verbatim: "MacClean"))
            .accessibilityValue(model.keepAwake.isActive ? Text("Keep screen awake") : Text(verbatim: ""))
    }
}
