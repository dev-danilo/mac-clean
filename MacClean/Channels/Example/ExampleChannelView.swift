import CleanCore
import SwiftUI

struct ExampleChannelView: View {
    @Bindable var model: ExampleChannelModel

    @Environment(AppServices.self) private var services
    @Environment(ChannelFindings.self) private var findings
    @SceneStorage("inspectorShown") private var showsInspector = true
    @State private var showsAddPath = false

    var body: some View {
        CheckableTreeView(tree: $model.tree, selection: $model.rowSelection, onProtect: protect) { item in
            ExampleRowLabel(item: item)
        }
        .overlay {
            if model.hasScanned && model.tree.nodeCount == 0 {
                ContentUnavailableView {
                    Label("No Example Items", systemImage: "testtube.2")
                } description: {
                    Text("Scan again to recreate the example items.")
                }
            } else if !model.hasScanned {
                ProgressView()
            }
        }
        .windowTitle("Example", subtitle: "Fake items in the temporary folder")
        .toolbar { toolbar }
        .inspector(isPresented: $showsInspector) {
            SelectionInspector(
                summary: model.selection,
                foundBytes: model.tree.totalSize,
                destination: model.destination.plan,
                actionTitle: actionTitle,
                unavailableReason: services.startupError
            ) {
                model.startCleanup(with: services.cleanup)
            }
            .inspectorColumnWidth(min: 240, ideal: 280, max: 360)
        }
        .sheet(item: $model.session) { session in
            CleanupSheet(session: session, actionTitle: actionTitle)
        }
        .sheet(isPresented: $showsAddPath) {
            AddPathSheet { path in
                Task { await model.add(path: path, protectedItems: services.protectedItems) }
            }
        }
        .alert("The Example Could Not Be Updated", isPresented: $model.showsError) {
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
        .onChange(of: model.session?.phase) { _, phase in
            guard case .finished = phase, let session = model.session else { return }
            model.finishCleanup(session)
        }
        .onChange(of: model.tree.totalSize, initial: true) { _, total in
            findings.set(total, for: .example)
        }
        .task {
            await model.scanIfNeeded(protectedItems: services.protectedItems)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem {
            Picker("Destination", selection: $model.destination) {
                Text("Trash").tag(ExampleDestination.trash)
                Text("Delete Permanently").tag(ExampleDestination.permanent)
            }
            .pickerStyle(.menu)
            .accessibilityLabel(Text("Destination"))
        }
        ToolbarItemGroup {
            Button("Add Path…", systemImage: "plus") {
                showsAddPath = true
            }
            Button("Scan Again", systemImage: "arrow.clockwise") {
                Task { await model.scan(protectedItems: services.protectedItems) }
            }
            .keyboardShortcut("r")
            .disabled(model.isScanning)
            .help(Text("Scans again and recreates the example items that are missing"))
        }
        ToolbarItem {
            Button("Show or Hide Selected", systemImage: "sidebar.trailing") {
                showsInspector.toggle()
            }
        }
    }

    private var actionTitle: LocalizedStringResource {
        switch model.destination {
        case .trash: "Clean"
        case .permanent: "Delete Permanently"
        }
    }

    private func protect(_ keys: Set<String>) {
        model.protect(keys, in: services.protectedItems)
    }
}
