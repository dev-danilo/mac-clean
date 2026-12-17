import CleanCore
import SwiftUI

struct PermissionsSettingsView: View {
    @State private var states: [PermissionKind: PermissionState] = [:]

    var body: some View {
        Form {
            ForEach(PermissionKind.allCases, id: \.self) { kind in
                Section {
                    LabeledContent {
                        Button("Open Settings…") {
                            Permissions.openSettings(for: kind)
                        }
                    } label: {
                        Label {
                            Text(kind.title)
                            Text((states[kind] ?? .unknown).title)
                        } icon: {
                            Image(systemName: states[kind] == .granted ? "checkmark.circle.fill" : "circle.dashed")
                                .foregroundStyle(states[kind] == .granted ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                        }
                    }
                } footer: {
                    Text(kind.purpose)
                }
            }
        }
        .formStyle(.grouped)
        .frame(height: 440)
        .task { states = await Permissions.current() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { states = await Permissions.current() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            Task { states = await Permissions.current() }
        }
    }
}

extension PermissionKind {
    var title: LocalizedStringKey {
        switch self {
        case .fullDiskAccess: "Full Disk Access"
        case .finderAutomation: "Finder Automation"
        case .notifications: "Notifications"
        case .loginItem: "Login Item"
        }
    }

    var purpose: LocalizedStringKey {
        switch self {
        case .fullDiskAccess: "Without it, macOS hides part of the Library and scans find less."
        case .finderAutomation: "Removes App Store apps through the Finder."
        case .notifications: "Scheduled scans and alerts."
        case .loginItem: "Opens MacClean when you log in."
        }
    }
}

extension PermissionState {
    var title: LocalizedStringKey {
        switch self {
        case .granted: "Allowed"
        case .denied: "Not allowed"
        case .notAsked: "Not requested yet"
        case .unknown: "Unknown"
        }
    }
}
