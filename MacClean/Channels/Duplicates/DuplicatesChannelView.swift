import AppKit
import CleanCore
import QuickLook
import Scanners
import SwiftUI
import UniformTypeIdentifiers

struct DuplicatesChannelView: View {
    @Bindable var model: DuplicatesModel

    @Environment(AppServices.self) private var services
    @Environment(ChannelFindings.self) private var findings
    @AppStorage(PreferenceKey.inspectorShown) private var showsInspector = true
    @State private var choosesFolder = false
    @State private var previewURL: URL?

    var body: some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                options
            }
            .overlay {
                overlay
            }
            .windowTitle("Duplicates", subtitle: model.isScanning ? "Scanning…" : nil)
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
                    summary: model.selection,
                    foundBytes: model.foundBytes,
                    destination: .trash,
                    actionTitle: "Remove",
                    unavailableReason: services.startupError
                ) {
                    model.startCleanup(with: services.cleanup)
                }
            }
            .fileImporter(isPresented: $choosesFolder, allowedContentTypes: [.folder]) { result in
                if case .success(let folder) = result {
                    services.duplicateScope.add(folder)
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
                findings.set(total, for: .channel(.duplicates))
            }
            .onChange(of: services.duplicateScope.selection) {
                model.syncWithScope()
            }
            .onChange(of: model.session == nil) {
                model.syncWithScope()
            }
            .onAppear {
                model.policy = services.policy
                model.scope = services.duplicateScope
                model.syncWithScope()
            }
    }

    @ViewBuilder
    private var content: some View {
        switch model.mode {
        case .copies:
            CheckableTreeView(tree: $model.tree, selection: $model.rowSelection, onProtect: protect) { row in
                DuplicateRowLabel(row: row)
            }
        case .photos:
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    ForEach(model.tree.roots.map(model.tree.key(of:)), id: \.self) { group in
                        ScrollView(.horizontal) {
                            LazyHStack(alignment: .top, spacing: 16) {
                                ForEach(keys(in: group), id: \.self) { key in
                                    if let node = model.tree.id(forKey: key) {
                                        tile(node)
                                    }
                                }
                            }
                        }
                        Divider()
                    }
                }
                .padding()
            }
            .quickLookPreview($previewURL)
        }
    }

    private func keys(in group: String) -> [String] {
        model.tree.id(forKey: group).map { model.tree.children(of: $0).map(model.tree.key(of:)) } ?? []
    }

    @ViewBuilder
    private func tile(_ node: SelectionTree<DuplicateRow>.NodeID) -> some View {
        if case .photo(let photo, let isKept) = model.tree.payload(of: node) {
            PhotoTile(photo: photo, isKept: isKept, state: model.tree.state(of: node)) { checked in
                model.tree.setChecked(checked, for: node)
            }
            .onTapGesture(count: 2) {
                previewURL = photo.file.url
            }
            .focusable()
            .onKeyPress("p") {
                protect([model.tree.key(of: node)])
                return .handled
            }
            .accessibilityAction(named: Text("Quick Look")) {
                previewURL = photo.file.url
            }
            .contextMenu {
                Button("Quick Look", systemImage: "eye") {
                    previewURL = photo.file.url
                }
                Button("Show in Finder", systemImage: "folder") {
                    NSWorkspace.shared.activateFileViewerSelecting([photo.file.url])
                }
                Button("Protect", systemImage: "lock.shield") {
                    protect([model.tree.key(of: node)])
                }
            }
        }
    }

    @ViewBuilder
    private var overlay: some View {
        if model.isScanning && model.tree.nodeCount == 0 {
            ProgressView("Scanning…")
        } else if model.scanFailed {
            ContentUnavailableView {
                Label("The Folders Could Not Be Scanned", systemImage: "exclamationmark.triangle")
            }
        } else if model.hasScanned && model.tree.nodeCount == 0 {
            ContentUnavailableView {
                Label(model.mode == .copies ? "No Duplicates Found" : "No Similar Photos Found", systemImage: "doc.on.doc")
            }
        }
    }

    private var options: some View {
        VStack(alignment: .leading) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    modePicker
                    typePicker
                    Spacer()
                    actions
                }
                VStack(alignment: .leading) {
                    HStack {
                        modePicker
                        typePicker
                    }
                    actions
                }
                VStack(alignment: .leading) {
                    modePicker
                    typePicker
                    actions
                }
            }
            Text(model.mode == .copies ? "One copy always stays. The others come checked." : "One photo of each group always stays. Check the ones to remove.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var modePicker: some View {
        Picker("Mode", selection: $model.mode) {
            Text("Identical Files").tag(DuplicateMode.copies)
            Text("Similar Photos").tag(DuplicateMode.photos)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
    }

    @ViewBuilder
    private var typePicker: some View {
        if model.mode == .copies {
            Picker("Type", selection: $model.filter) {
                Text("All Types").tag(DuplicateFilter.all)
                Text("Videos").tag(DuplicateFilter.videos)
                Text("Photos").tag(DuplicateFilter.photos)
                Text("Installers").tag(DuplicateFilter.installers)
                Text("Documents").tag(DuplicateFilter.documents)
            }
            .fixedSize()
        }
    }

    private var actions: some View {
        HStack {
            Button("Check All") {
                model.tree.setAll(true)
            }
            .disabled(model.tree.nodeCount == 0)
            .fixedSize()
            Button("Uncheck All") {
                model.tree.setAll(false)
            }
            .disabled(model.selection.count == 0)
            .fixedSize()
            Menu("Folders") {
                Text("Downloads, Documents and Desktop")
                ForEach(services.duplicateScope.addedFolders, id: \.self) { folder in
                    Button("Remove \(folder.lastPathComponent)", systemImage: "minus.circle") {
                        services.duplicateScope.remove(folder)
                    }
                }
                Divider()
                Button("Add Folder…", systemImage: "plus") {
                    choosesFolder = true
                }
                Toggle("Include Project Dependencies", isOn: Bindable(services.duplicateScope).includesDependencies)
            }
            .fixedSize()
        }
    }

    private func protect(_ keys: Set<String>) {
        model.protect(keys, in: services.protectedItems)
    }
}
