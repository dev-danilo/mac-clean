import CleanCore
import SwiftUI

struct ReportSettingsView: View {
    @Environment(AppServices.self) private var services
    @State private var states: [PermissionKind: PermissionState] = [:]
    @State private var entries: [DiagnosticsReport.Entry] = []
    @State private var copied = false

    var body: some View {
        Form {
            Section("Space freed") {
                ForEach(entries.filter { $0.freedBytes > 0 }, id: \.channel) { entry in
                    LabeledContent {
                        Text(bytes: entry.freedBytes)
                    } label: {
                        Text(entry.channel.title)
                    }
                }
                LabeledContent("Total") {
                    Text(bytes: services.cleanup?.ledger.totalBytes ?? 0)
                }
            }
            Section {
                ForEach(warnings, id: \.self) { kind in
                    LabeledContent {
                        Button("Fix…") {
                            Permissions.openSettings(for: kind)
                        }
                    } label: {
                        Label(kind.purpose, systemImage: "exclamationmark.triangle")
                    }
                }
                Button(copied ? "Copied" : "Copy Report", action: copy)
            } header: {
                Text("Diagnostics")
            } footer: {
                Text("Permissions and last scans. No file names.")
            }
        }
        .formStyle(.grouped)
        .frame(height: 440)
        .task { await refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await refresh() }
        }
    }

    private var warnings: [PermissionKind] {
        [.fullDiskAccess, .finderAutomation, .notifications].filter { states[$0] == .denied }
    }

    private func refresh() async {
        states = await Permissions.current()
        entries = Channel.allCases.map { channel in
            DiagnosticsReport.Entry(
                channel: channel,
                lastScan: ScanLog.date(of: channel),
                freedBytes: services.cleanup?.ledger.bytes(for: channel) ?? 0
            )
        }
        copied = false
    }

    private func copy() {
        let report = DiagnosticsReport(
            appVersion: AboutSettingsView.version,
            systemVersion: ProcessInfo.processInfo.operatingSystemVersion,
            permissions: states,
            entries: entries
        )
        NSPasteboard.general.clearContents()
        copied = NSPasteboard.general.setString(report.text, forType: .string)
    }
}
