import SwiftUI

struct SettingsView: View {
    var body: some View {
        ContentUnavailableView(
            "Settings",
            systemImage: "gearshape",
            description: Text("Settings will be built in a later stage.")
        )
        .frame(width: 460, height: 280)
    }
}
