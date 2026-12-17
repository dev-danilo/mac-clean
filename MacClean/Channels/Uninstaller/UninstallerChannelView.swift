import CleanCore
import Scanners
import SwiftUI

struct UninstallerChannelView: View {
    @Bindable var model: UninstallerModel

    @Environment(AppServices.self) private var services
    @AppStorage(PreferenceKey.inspectorShown) private var showsInspector = true

    var body: some View {
        HStack(spacing: 0) {
            List(model.visibleFootprints, selection: $model.selectedApp) { footprint in
                AppFootprintRow(footprint: footprint)
                    .tag(footprint.app.url)
            }
            .frame(minWidth: 200, idealWidth: 240, maxWidth: 240)
            .overlay {
                if model.isScanning && model.footprints.isEmpty {
                    ProgressView("Scanning…")
                }
            }
            Divider()
            detail
                .frame(minWidth: 210, maxWidth: .infinity, maxHeight: .infinity)
        }
        .searchable(text: $model.searchText, placement: .toolbar, prompt: Text("Search Apps"))
        .windowTitle("Uninstaller", subtitle: model.isScanning ? "Scanning…" : nil)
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
            if let app = model.selectedFootprint?.app, app.isSecuritySoftware {
                SecurityAppInspector(app: app)
            } else {
                SelectionInspector(
                    summary: model.selection,
                    foundBytes: model.selectedFootprint?.totalSize ?? 0,
                    destination: .trash,
                    actionTitle: "Uninstall",
                    unavailableReason: services.startupError
                ) {
                    model.uninstall(with: services.cleanup)
                }
            }
        }
        .sheet(item: $model.session) { session in
            CleanupSheet(session: session, actionTitle: "Uninstall")
        }
        .alert(quitTitle, isPresented: quitBinding, presenting: model.quitRequest) { app in
            Button("Quit and Uninstall") {
                Task { await model.quitAndUninstall(app, with: services.cleanup) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The app may ask to save open documents.")
        }
        .alert("The App Could Not Be Uninstalled", isPresented: $model.showsError) {
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
        .onChange(of: model.session?.phase) { _, phase in
            guard case .finished = phase, let session = model.session else { return }
            model.finishCleanup(session)
        }
        .onAppear {
            model.scanIfNeeded(services: services)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let footprint = model.selectedFootprint {
            CheckableTreeView(tree: $model.tree, selection: $model.rowSelection, onProtect: protect) { row in
                LeftoverRowLabel(row: row)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        appTitle(footprint)
                        Spacer()
                        Text("Everything it spread")
                            .foregroundStyle(.secondary)
                            .fixedSize()
                    }
                    HStack {
                        appTitle(footprint)
                        Spacer(minLength: 0)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
                .accessibilityElement(children: .combine)
            }
        } else {
            ContentUnavailableView {
                Label("Choose an App", systemImage: "xmark.app")
            } description: {
                Text("See everything it spread before you uninstall it.")
            }
        }
    }

    private func appTitle(_ footprint: AppFootprint) -> some View {
        HStack {
            AppIcon(url: footprint.app.url, size: 32)
            VStack(alignment: .leading) {
                Text(verbatim: footprint.app.name)
                    .font(.headline)
                Text(footprint.app.origin.title)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }

    private var quitTitle: LocalizedStringResource {
        "Quit “\(model.quitRequest?.name ?? "")” to Uninstall It?"
    }

    private var quitBinding: Binding<Bool> {
        Binding {
            model.quitRequest != nil
        } set: { shown in
            if !shown {
                model.quitRequest = nil
            }
        }
    }

    private func protect(_ keys: Set<String>) {
        model.protect(keys, in: services.protectedItems)
    }
}
