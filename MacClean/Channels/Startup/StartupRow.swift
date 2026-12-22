import AppKit
import CleanCore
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
            ItemIcon(path: entry.appPath)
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

private struct ItemIcon: View {
    let path: String?

    var body: some View {
        Group {
            if let path, FileManager.default.fileExists(atPath: path) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                    .resizable()
            } else {
                Image(systemName: "gearshape")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 32, height: 32)
        .accessibilityHidden(true)
    }
}

private extension StartupEntry {
    var appPath: String? {
        guard let components = program?.pathComponents,
              let index = components.firstIndex(where: { $0.hasSuffix(".app") }) else { return nil }
        return NSString.path(withComponents: Array(components[...index]))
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

struct LoginItemRow: View {
    let item: LoginItem
    let onRemove: () -> Void

    var body: some View {
        HStack {
            ItemIcon(path: item.path)
            VStack(alignment: .leading) {
                Text(verbatim: item.name)
                    .lineLimit(1)
                if let path = item.path {
                    Text(verbatim: path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Button("Remove…", action: onRemove)
        }
    }
}

struct BackgroundItemRow: View {
    let item: BackgroundItem

    var body: some View {
        HStack {
            ItemIcon(path: item.appPath)
            VStack(alignment: .leading) {
                Text(verbatim: item.name)
                    .lineLimit(1)
                if let developer = item.developer {
                    Text(verbatim: developer)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(item.isAllowed ? "Allowed" : "Blocked")
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
