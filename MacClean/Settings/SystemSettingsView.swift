import SwiftUI

struct SystemSettingsView: View {
    @AppStorage(PreferenceKey.soundsEnabled) private var soundsEnabled = true

    var body: some View {
        Form {
            Section {
                Toggle("Play sounds", isOn: $soundsEnabled)
            } footer: {
                Text("A click on the main buttons and a sound when a cleanup finishes.")
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}
