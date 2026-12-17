import CleanCore
import Scanners
import SwiftUI

struct TrashChannelView: View {
    @Bindable var model: TrashModel

    @Environment(AppServices.self) private var services
    @Environment(ChannelFindings.self) private var findings
    @AppStorage(PreferenceKey.inspectorShown) private var showsInspector = true

    var body: some View {
        List(model.items) { item in
            HStack {
                FileIcon(url: item.url)
                VStack(alignment: .leading) {
                    Text(verbatim: item.name)
                    if let date = item.trashedAt {
                        Text("Moved to the Trash \(date, format: .relative(presentation: .named))")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(bytes: item.size)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Label("Still using disk space. Emptying deletes for good: hold the button until the bar fills.", systemImage: "info.circle")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
        }
        .overlay {
            if model.needsFullDiskAccess {
                ContentUnavailableView {
                    Label("MacClean Can't Read the Trash", systemImage: "lock")
                } description: {
                    Text("Allow Full Disk Access to MacClean in System Settings › Privacy & Security, then scan again.")
                } actions: {
                    Button("Open Privacy Settings") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
                    }
                }
            } else if model.isScanning && model.items.isEmpty {
                ProgressView("Scanning…")
            } else if model.scanFailed {
                ContentUnavailableView {
                    Label("The Trash Could Not Be Read", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("Scan again. If it keeps failing, open the Trash in Finder.")
                }
            } else if model.hasScanned && model.items.isEmpty {
                ContentUnavailableView {
                    Label("The Trash Is Empty", systemImage: "trash")
                }
            }
        }
        .windowTitle("Trash", subtitle: model.isScanning ? "Scanning…" : nil)
        .toolbar {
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
                summary: model.summary,
                foundBytes: model.totalBytes,
                destination: .permanent(.trashContents),
                actionTitle: "Empty Trash",
                unavailableReason: services.startupError
            ) {
                model.startCleanup(with: services.cleanup)
            }
        }
        .sheet(item: $model.session) { session in
            CleanupSheet(session: session, actionTitle: "Empty Trash")
        }
        .onChange(of: model.session?.phase) { _, phase in
            guard case .finished = phase, let session = model.session else { return }
            model.finishCleanup(session)
        }
        .onChange(of: model.totalBytes, initial: true) { _, total in
            findings.set(total, for: .channel(.trash))
        }
        .onAppear {
            model.scanIfNeeded()
        }
    }
}
