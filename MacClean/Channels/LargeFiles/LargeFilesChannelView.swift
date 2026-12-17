import CleanCore
import Scanners
import SwiftUI

struct LargeFilesChannelView: View {
    @Bindable var model: LargeFilesModel

    @Environment(AppServices.self) private var services
    @Environment(ChannelFindings.self) private var findings
    @AppStorage(PreferenceKey.inspectorShown) private var showsInspector = true

    var body: some View {
        CheckableTreeView(tree: $model.tree, selection: $model.rowSelection, onProtect: protect) { file in
            LargeFileRowLabel(file: file)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            filters
        }
        .overlay {
            if model.isScanning && model.tree.nodeCount == 0 {
                ProgressView("Scanning…")
            } else if model.scanFailed {
                ContentUnavailableView {
                    Label("This Disk Could Not Be Scanned", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("Check that it is still connected, then scan again.")
                }
            } else if model.hasScanned && model.tree.nodeCount == 0 {
                ContentUnavailableView {
                    Label("No Large Files Found", systemImage: "doc.badge.clock")
                } description: {
                    Text("Try a lower minimum size or another age.")
                }
            }
        }
        .windowTitle("Large & Old Files", subtitle: subtitle)
        .toolbar {
            ToolbarItem {
                Picker("Disk", selection: $model.volume) {
                    ForEach(model.volumes) { volume in
                        Text(verbatim: volume.isHome ? String(localized: "Home") : volume.name).tag(volume)
                    }
                }
            }
            ToolbarItem {
                Button("Scan Again", systemImage: "arrow.clockwise") {
                    model.scan()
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
            findings.set(total, for: .channel(.largeAndOld))
        }
        .onAppear {
            model.policy = services.policy
            model.refreshVolumes()
            model.scanIfNeeded()
        }
    }

    private var filters: some View {
        HStack {
            Picker("Minimum Size", selection: $model.filter.minimumBytes) {
                ForEach(LargeFileFilter.selectableMinimums, id: \.self) { bytes in
                    Text(bytes: bytes).tag(bytes)
                }
            }
            Picker("Type", selection: $model.filter.kind) {
                Text("All Types").tag(FileKind?.none)
                ForEach(FileKind.allCases, id: \.self) { kind in
                    Text(kind.title).tag(FileKind?.some(kind))
                }
            }
            Picker("Age", selection: $model.filter.age) {
                ForEach(LargeFileFilter.Age.allCases, id: \.self) { age in
                    Text(age.title).tag(age)
                }
            }
            Picker("Sort by", selection: $model.filter.order) {
                ForEach(LargeFileFilter.Order.allCases, id: \.self) { order in
                    Text(order.title).tag(order)
                }
            }
            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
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
