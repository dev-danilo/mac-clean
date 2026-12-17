import ServiceManagement
import SwiftUI

struct LaunchAtLoginSection: View {
    @State private var status = SMAppService.mainApp.status
    @State private var errorMessage: String?

    var body: some View {
        Section {
            Toggle("Open at login", isOn: isEnabled)
            if status == .requiresApproval {
                Button("Allow in System Settings…") {
                    SMAppService.openSystemSettingsLoginItems()
                }
            }
        } footer: {
            if let errorMessage {
                Text(verbatim: errorMessage)
                    .foregroundStyle(.red)
            } else {
                Text("At login only the menu bar icon appears.")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
    }

    private var isEnabled: Binding<Bool> {
        Binding {
            status == .enabled || status == .requiresApproval
        } set: { enabled in
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription
            }
            status = SMAppService.mainApp.status
        }
    }
}
