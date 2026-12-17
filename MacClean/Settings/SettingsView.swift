import SwiftUI

struct SettingsView: View {
    let window: MainWindowController
    let onboarding: OnboardingWindowController

    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") {
                GeneralSettingsView()
            }
            Tab("System", systemImage: "desktopcomputer") {
                SystemSettingsView()
            }
            Tab("Permissions", systemImage: "hand.raised") {
                PermissionsSettingsView()
            }
            Tab("Schedule", systemImage: "calendar.badge.clock") {
                ScheduleSettingsView()
            }
            Tab("Items", systemImage: "list.bullet") {
                ItemsSettingsView(window: window)
            }
            Tab("Report", systemImage: "chart.bar") {
                ReportSettingsView()
            }
            Tab("About", systemImage: "info.circle") {
                AboutSettingsView(onboarding: onboarding)
            }
        }
        .frame(width: 600)
    }
}
