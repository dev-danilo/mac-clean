import CleanCore
import SwiftUI
import UniformTypeIdentifiers

struct ItemsSettingsView: View {
    let window: MainWindowController

    @Environment(AppServices.self) private var services
    @State private var protected: [URL] = []
    @State private var choosesFolder = false
    @State private var errorMessage: String?

    var body: some View {
        Form {
            protectedSection
            searchSection
        }
        .formStyle(.grouped)
        .frame(height: 440)
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            refresh()
        }
        .fileImporter(isPresented: $choosesFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let folder) = result {
                services.duplicateScope.add(folder)
            }
        }
    }

    private var protectedSection: some View {
        Section {
            if protected.isEmpty {
                Text("No protected items")
                    .foregroundStyle(.secondary)
            }
            ForEach(protected, id: \.self) { url in
                row(url, action: "Remove Protection") {
                    unprotect(url)
                }
            }
        } header: {
            Text("Protected items")
        } footer: {
            if let errorMessage {
                Text(verbatim: errorMessage)
                    .foregroundStyle(.red)
            } else {
                Text("Protected items never show up in scans. Press P on an item to protect it.")
            }
        }
    }

    private var searchSection: some View {
        Section("Where to look for duplicates") {
            Text("Downloads, Documents and Desktop")
            ForEach(services.duplicateScope.addedFolders, id: \.self) { folder in
                row(folder, action: "Remove Folder") {
                    services.duplicateScope.remove(folder)
                }
            }
            Button("Add Folder…") {
                choosesFolder = true
            }
            Toggle("Include Project Dependencies", isOn: Bindable(services.duplicateScope).includesDependencies)
        }
    }

    private func row(_ url: URL, action: LocalizedStringKey, perform: @escaping () -> Void) -> some View {
        LabeledContent {
            Button(action, action: perform)
        } label: {
            Text(verbatim: url.path(percentEncoded: false))
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private func refresh() {
        protected = services.protectedItems?.items ?? []
    }

    private func unprotect(_ url: URL) {
        do {
            try services.protectedItems?.unprotect(url)
            errorMessage = nil
            window.reloadResults()
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }
}
