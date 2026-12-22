import AppKit
import CleanCore
import Scanners
import SwiftUI
import SystemTools

struct StartupChannelView: View {
    @Bindable var model: StartupModel
    let onOpenLeftovers: () -> Void

    @Environment(AppServices.self) private var services
    @Environment(\.openURL) private var openURL
    @State private var selection: URL?

    private static let loginItemsSettings = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")

    var body: some View {
        List(selection: $selection) {
            Section("Open at Login") {
                if model.showsLoginItems {
                    ForEach(model.loginItems) { item in
                        LoginItemRow(item: item) {
                            model.pendingRemoval = item
                        }
                    }
                } else {
                    Button("Show Apps That Open at Login") {
                        model.showLoginItems()
                    }
                }
            }
            Section("App Background Activity") {
                if let items = model.backgroundItems {
                    ForEach(items) { item in
                        BackgroundItemRow(item: item)
                    }
                    if items.isEmpty {
                        Text("No background activity found.")
                            .foregroundStyle(.secondary)
                    }
                } else if model.isReadingBackgroundItems {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Button("Show Background Activity…") {
                        model.readBackgroundItems()
                    }
                }
            }
            if !model.entries.isEmpty {
                Section("Background Items") {
                    ForEach(model.entries) { entry in
                        StartupRow(
                            entry: entry,
                            isBusy: model.busy.contains(entry.id),
                            onToggle: { model.set(entry, enabled: $0, services: services) },
                            onOpenLeftovers: onOpenLeftovers
                        )
                        .tag(entry.id)
                    }
                }
            }
        }
        .contextMenu(forSelectionType: URL.self) { keys in
            if let entry = model.entries.first(where: { keys.contains($0.id) }) {
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([entry.plist])
                }
                if entry.isEnabled {
                    Button("Protect") {
                        model.protect(entry, services: services)
                    }
                }
                if entry.isOrphan && entry.isEnabled && entry.folder != .localDaemons {
                    Button("Move to Trash…", role: .destructive) {
                        model.pendingTrash = entry
                    }
                }
            }
        }
        .onKeyPress("p") {
            guard let entry = model.entries.first(where: { $0.id == selection }), entry.isEnabled else { return .ignored }
            model.protect(entry, services: services)
            return .handled
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Text("Turning off is reversible: you can turn it on again later.")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Open Login Items Settings") {
                    if let url = Self.loginItemsSettings {
                        openURL(url)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
        .overlay {
            if model.isScanning && model.entries.isEmpty {
                ProgressView("Scanning…")
            }
        }
        .windowTitle("Login Items", subtitle: model.isScanning ? "Scanning…" : nil)
        .toolbar {
            ToolbarItem {
                Button("Scan Again", systemImage: "arrow.clockwise") {
                    model.scan(services: services)
                }
                .keyboardShortcut("r")
                .disabled(model.isScanning)
            }
        }
        .confirmationDialog("Move this orphan item to the Trash?", isPresented: asksToTrash, presenting: model.pendingTrash) { entry in
            Button("Move to Trash", role: .destructive) {
                model.moveToTrash(entry, services: services)
            }
        } message: { entry in
            Text(verbatim: entry.name)
        }
        .confirmationDialog("Stop opening this app at login?", isPresented: asksToRemove, presenting: model.pendingRemoval) { item in
            Button("Remove", role: .destructive) {
                model.remove(item)
            }
        } message: { item in
            Text("“\(item.name)” stays installed. You can add it again in System Settings.")
        }
        .alert("The Item Could Not Be Changed", isPresented: $model.showsError) {
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
        .onAppear {
            model.scanIfNeeded(services: services)
        }
    }

    private var asksToRemove: Binding<Bool> {
        Binding {
            model.pendingRemoval != nil
        } set: { shown in
            if !shown {
                model.pendingRemoval = nil
            }
        }
    }

    private var asksToTrash: Binding<Bool> {
        Binding {
            model.pendingTrash != nil
        } set: { shown in
            if !shown {
                model.pendingTrash = nil
            }
        }
    }
}
