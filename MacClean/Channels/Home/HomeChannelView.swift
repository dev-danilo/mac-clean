import CleanCore
import Scanners
import SwiftUI
import SystemMonitor

struct HomeChannelView: View {
    @Bindable var model: HomeModel
    let openChannel: (Channel) -> Void

    @Environment(AppServices.self) private var services
    @Environment(ChannelFindings.self) private var findings
    @AppStorage(PreferenceKey.inspectorShown) private var showsInspector = true
    @State private var monitor = SystemMonitor()
    @State private var volume: BootVolume?

    var body: some View {
        @Bindable var junk = model.junk
        VStack(spacing: 0) {
            header
            Divider()
            CheckableTreeView(tree: $junk.tree, selection: $junk.rowSelection, onProtect: protect) { row in
                JunkRowLabel(row: row)
            } footer: {
                ForEach(model.junk.pending) { category in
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
                leftoversRow
            }
        }
        .windowTitle("Home", subtitle: subtitle)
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
                summary: model.junk.selection,
                foundBytes: model.junk.foundBytes,
                destination: .trash,
                actionTitle: "Clean",
                unavailableReason: services.startupError
            ) {
                model.junk.startCleanup(with: services.cleanup)
            }
        }
        .sheet(item: $junk.session) { session in
            CleanupSheet(session: session, actionTitle: "Clean")
        }
        .alert("The List Could Not Be Updated", isPresented: $junk.showsError) {
        } message: {
            Text(verbatim: model.junk.errorMessage ?? "")
        }
        .onChange(of: model.junk.session?.phase) { _, phase in
            guard case .finished = phase, let session = model.junk.session else { return }
            model.junk.finishCleanup(session)
        }
        .onChange(of: model.junk.foundBytes, initial: true) { _, total in
            findings.set(total, for: .channel(.systemJunk))
        }
        .onChange(of: model.leftovers.foundBytes, initial: true) { _, total in
            findings.set(total, for: .channel(.leftovers))
        }
        .onAppear {
            model.scanIfNeeded(services: services)
        }
        .task {
            await model.observe(monitor)
        }
        .task {
            volume = await BootVolume.read()
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification).map({ _ in () }) {
                volume = await BootVolume.read()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(bytes: model.foundBytes)
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("of junk found")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                if model.isScanning {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .frame(maxWidth: 320)
                }
            }
            .accessibilityElement(children: .combine)
            HStack {
                Text("Macintosh HD")
                    .font(.headline)
                Spacer()
                Picker("Disk", selection: $model.diskView) {
                    Text("Before").tag(DiskView.before)
                    Text("After").tag(DiskView.after)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 160)
            }
            if let usage = model.diskUsage(of: volume) {
                DiskUsageBar(usage: usage)
            }
            MonitorGauges(sample: model.sample, disk: model.diskUsage(of: volume))
        }
        .padding()
    }

    private var leftoversRow: some View {
        Label {
            HStack {
                Text("App Leftovers")
                Spacer()
                if model.leftovers.isScanning {
                    Text("Scanning…")
                        .foregroundStyle(.secondary)
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text(bytes: model.leftovers.foundBytes)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Button("Review") {
                        openChannel(.leftovers)
                    }
                }
            }
        } icon: {
            Image(systemName: Channel.leftovers.symbolName)
        }
        .accessibilityElement(children: .combine)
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
        model.junk.protect(keys, in: services.protectedItems)
    }
}
