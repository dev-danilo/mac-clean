import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") {
                GeneralSettingsView()
            }
            Tab("Schedule", systemImage: "calendar.badge.clock") {
                ScheduleSettingsView()
            }
            Tab("System", systemImage: "desktopcomputer") {
                SystemSettingsView()
            }
        }
        .frame(width: 520)
    }
}
