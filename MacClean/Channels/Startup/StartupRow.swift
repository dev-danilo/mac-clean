import Scanners
import SwiftUI
import SystemTools

struct StartupRow: View {
    let entry: StartupEntry
    let isBusy: Bool
    let onToggle: @MainActor (Bool) -> Void
    let onOpenLeftovers: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(verbatim: entry.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack {
                    Text(entry.folder.kind)
                    if let owner = entry.ownerName {
                        Text(verbatim: owner)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if entry.isOrphan {
                Button("Orphan", systemImage: "exclamationmark.triangle", action: onOpenLeftovers)
                    .buttonStyle(.borderless)
                    .foregroundStyle(.orange)
                    .help("The program is gone. Open App Leftovers.")
            }
            if isBusy {
                ProgressView()
                    .controlSize(.small)
            }
            Toggle(entry.name, isOn: Binding(get: { entry.isEnabled }, set: onToggle))
                .toggleStyle(.switch)
                .labelsHidden()
                .disabled(isBusy || (entry.isEnabled && entry.label == nil))
        }
    }
}

extension StartupFolder {
    var kind: LocalizedStringResource {
        switch self {
        case .userAgents: "Agent"
        case .localAgents: "Agent for all users"
        case .localDaemons: "System service"
        }
    }
}
