import AppKit
import Scanners
import SwiftUI

struct SecurityAppInspector: View {
    let app: InstalledApp

    var body: some View {
        Form {
            Section {
                Label("Security Software", systemImage: "lock.shield")
                    .font(.headline)
                Text("Removing it here would leave its system extensions behind. Use the uninstaller from its developer.")
                    .fixedSize(horizontal: false, vertical: true)
                if let uninstaller = app.vendorUninstaller {
                    Button("Open Uninstaller") {
                        NSWorkspace.shared.open(uninstaller)
                    }
                } else {
                    Text("Look for the uninstaller on the developer's website.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}
