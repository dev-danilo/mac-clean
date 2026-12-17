import CleanCore
import FileWalker
import Scanners
import SwiftUI
import UniformTypeIdentifiers

private enum SpaceLensMode: String {
    case map
    case list
}

struct SpaceLensChannelView: View {
    @Bindable var model: SpaceLensModel

    @Environment(AppServices.self) private var services
    @AppStorage(PreferenceKey.inspectorShown) private var showsInspector = true
    @AppStorage("spaceLensMode") private var mode = SpaceLensMode.map
    @State private var choosesFolder = false
    @State private var fitsSideBySide = false

    var body: some View {
        content
            .windowTitle("Space Lens", subtitle: subtitle)
            .toolbar {
                ToolbarItem {
                    Picker("View", selection: $mode) {
                        Label("Map", systemImage: "chart.pie").tag(SpaceLensMode.map)
                        Label("List", systemImage: "list.bullet").tag(SpaceLensMode.list)
                    }
                    .pickerStyle(.segmented)
                }
                ToolbarItem {
                    Picker("Disk", selection: $model.volume) {
                        ForEach(model.volumes) { volume in
                            Text(verbatim: volume.isHome ? String(localized: "Home") : volume.name).tag(volume)
                        }
                    }
                }
                ToolbarItem {
                    Button("Choose Folder…", systemImage: "folder.badge.plus") {
                        choosesFolder = true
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
            .fileImporter(isPresented: $choosesFolder, allowedContentTypes: [.folder]) { result in
                if case .success(let folder) = result {
                    model.choose(folder: folder)
                }
            }
            .channelInspector(isPresented: $showsInspector) {
                SelectionInspector(
                    summary: model.selection,
                    foundBytes: model.map?.totalBytes ?? 0,
                    destination: .trash,
                    actionTitle: "Remove",
                    unavailableReason: services.startupError ?? (model.isScanning ? String(localized: "Scanning…") : nil)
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
            .onAppear {
                model.appear(policy: services.policy)
            }
    }

    @ViewBuilder
    private var content: some View {
        if let failed = model.failedRoot {
            ContentUnavailableView {
                Label("This Folder Could Not Be Read", systemImage: "eye.slash")
            } description: {
                Text(verbatim: failed.path(percentEncoded: false))
            }
        } else if let map = model.map, let layout = model.layout {
            VStack(spacing: 0) {
                breadcrumb(map)
                switch mode {
                case .map:
                    let arrangement = fitsSideBySide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
                    arrangement {
                        SunburstView(layout: layout, centerBytes: map.focus.size, open: model.open) {
                            model.open(Array(map.trail.dropLast()))
                        }
                        .padding()
                        .frame(minWidth: 200, maxWidth: .infinity, minHeight: 180, maxHeight: .infinity)
                        Divider()
                        SpaceListView(model: model, map: map)
                            .frame(maxWidth: fitsSideBySide ? 340 : .infinity, maxHeight: .infinity)
                    }
                case .list:
                    SpaceListView(model: model, map: map)
                }
            }
            .onGeometryChange(for: Bool.self) { $0.size.width >= 560 } action: { fitsSideBySide = $0 }
        } else {
            ProgressView("Scanning…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func breadcrumb(_ map: SpaceMap) -> some View {
        HStack {
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    Button(model.volume.isHome ? String(localized: "Home") : model.volume.name) {
                        model.open([])
                    }
                    ForEach(Array(map.trail.enumerated()), id: \.offset) { index, name in
                        Image(systemName: "chevron.forward")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Button(name) {
                            model.open(Array(map.trail.prefix(index + 1)))
                        }
                    }
                }
                .buttonStyle(.borderless)
            }
            .scrollIndicators(.never)
            Spacer()
            Text("\(map.items) items mapped")
                .foregroundStyle(.secondary)
                .monospacedDigit()
            if model.isScanning {
                ProgressView()
                    .controlSize(.small)
            }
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
}
