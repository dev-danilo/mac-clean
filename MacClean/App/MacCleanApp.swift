import SwiftUI
import SystemTools

@main
struct MacCleanApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @AppStorage(PreferenceKey.showsMenuBarAgent) private var showsMenuBarAgent = true

    var body: some Scene {
        MenuBarExtra(isInserted: $showsMenuBarAgent) {
            MenuBarPanel(window: appDelegate.mainWindow, model: appDelegate.menuBar)
                .appAppearance()
        } label: {
            MenuBarIcon(model: appDelegate.menuBar)
        }
        .menuBarExtraStyle(.window)
        .onChange(of: showsMenuBarAgent) { _, shows in
            if !shows {
                ActivationPolicy.showInDock()
            } else if !appDelegate.mainWindow.isOpen, !NSApp.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) {
                ActivationPolicy.hideFromDockIfAgentShown()
            }
        }
        .commands {
            SidebarCommands()
            InspectorCommands()
            ChannelCommands(window: appDelegate.mainWindow)
        }

        Settings {
            SettingsView(window: appDelegate.mainWindow, onboarding: appDelegate.onboarding)
                .environment(appDelegate.mainWindow.services)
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
