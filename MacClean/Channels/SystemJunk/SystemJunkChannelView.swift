import CleanCore
import Scanners
import SwiftUI

struct SystemJunkChannelView: View {
    @Bindable var model: SystemJunkModel

    @Environment(AppServices.self) private var services
    @Environment(ChannelFindings.self) private var findings
    @AppStorage(PreferenceKey.inspectorShown) private var showsInspector = true

    var body: some View {
        CheckableTreeView(tree: $model.tree, selection: $model.rowSelection, onProtect: protect) { row in
            JunkRowLabel(row: row)
        } footer: {
            ForEach(model.pending) { category in
                Label {
                    HStack {
                        Text(category.title)
                        Spacer()
                        Text("Scanning…")
                            .foregroundStyle(.secondary)
                        ProgressView()
                            .controlSize(.small)
                    }
                } icon: {
                    Image(systemName: category.symbolName)
                }
                .accessibilityElement(children: .combine)
            }
            ForEach(model.notices, id: \.category) { category, notice in
                Label {
                    Text(notice.explanation)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
        }
        .overlay {
            if model.hasScanned && model.tree.nodeCount == 0 && model.notices.isEmpty {
                ContentUnavailableView {
                    Label("No System Junk Found", systemImage: "sparkles")
                } description: {
                    Text("Scan again later.")
                }
            }
        }
        .windowTitle("System Junk", subtitle: subtitle)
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
                actionTitle: "Clean",
                unavailableReason: services.startupError
            ) {
                model.startCleanup(with: services.cleanup)
            }
        }
        .sheet(item: $model.session) { session in
            CleanupSheet(session: session, actionTitle: "Clean")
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
            findings.set(total, for: .channel(.systemJunk))
        }
        .onAppear {
            model.scanIfNeeded(services: services)
        }
    }

    private var subtitle: LocalizedStringResource? {
        if model.isScanning {
            return "Scanning…"
        }
        guard let lastScan = model.lastScan else { return nil }
        let seconds = Double(lastScan.duration.components.seconds) + Double(lastScan.duration.components.attoseconds) / 1e18
        return "Scanned at \(lastScan.date, format: .dateTime.hour().minute()) in \(seconds, format: .number.precision(.fractionLength(1))) s"
    }

    private func protect(_ keys: Set<String>) {
        model.protect(keys, in: services.protectedItems)
    }
}
