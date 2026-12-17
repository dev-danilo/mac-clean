import CleanCore
import SwiftUI

struct LeftoversChannelView: View {
    @Bindable var model: LeftoversModel

    @Environment(AppServices.self) private var services
    @Environment(ChannelFindings.self) private var findings
    @AppStorage(PreferenceKey.inspectorShown) private var showsInspector = true

    var body: some View {
        CheckableTreeView(tree: $model.tree, selection: $model.rowSelection, onProtect: protect) { row in
            LeftoverRowLabel(row: row)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Label("Found by name, so nothing is checked. Review and choose.", systemImage: "info.circle")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
        }
        .overlay {
            if model.isScanning && model.tree.nodeCount == 0 {
                ProgressView("Scanning…")
            } else if model.hasScanned && model.tree.nodeCount == 0 {
                ContentUnavailableView {
                    Label("No Leftovers Found", systemImage: "shippingbox")
                } description: {
                    Text("Scan again later.")
                }
            }
        }
        .windowTitle("App Leftovers", subtitle: model.isScanning ? "Scanning…" : nil)
        .toolbar {
            ToolbarItem {
                Button("Scan Again", systemImage: "arrow.clockwise") {
                    model.scan(services: services)
                }
                .keyboardShortcut("r")
                .disabled(model.isScanning)
            }
            ToolbarItem {
                Button("Show or Hide Selected", systemImage: "sidebar.trailing") {
                    showsInspector.toggle()
                }
            }
        }
        .channelInspector(isPresented: $showsInspector) {
            SelectionInspector(
                summary: model.selection,
                foundBytes: model.foundBytes,
                destination: .trash,
                actionTitle: "Remove",
                unavailableReason: services.startupError
            ) {
                model.startCleanup(with: services.cleanup)
            }
        }
        .sheet(item: $model.session) { session in
            CleanupSheet(session: session, actionTitle: "Remove")
        }
        .alert("The List Could Not Be Updated", isPresented: $model.showsError) {
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
        .onChange(of: model.session?.phase) { _, phase in
            guard case .finished = phase, let session = model.session else { return }
            model.finishCleanup(session)
        }
        .onChange(of: model.foundBytes, initial: true) { _, total in
            findings.set(total, for: .channel(.leftovers))
        }
        .onAppear {
            model.scanIfNeeded(services: services)
        }
    }

    private func protect(_ keys: Set<String>) {
        model.protect(keys, in: services.protectedItems)
    }
}
