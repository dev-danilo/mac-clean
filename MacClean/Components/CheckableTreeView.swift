import AppKit
import CleanCore
import QuickLook
import SwiftUI

struct CheckableTreeView<Payload: Sendable, Label: View, Footer: View>: View {
    @Binding var tree: SelectionTree<Payload>
    @Binding var selection: Set<String>
    let onProtect: (Set<String>) -> Void
    @ContentBuilder let label: (Payload) -> Label
    @ContentBuilder let footer: () -> Footer

    @State private var previewURL: URL?

    var body: some View {
        List(selection: $selection) {
            OutlineGroup(rows, children: \.children) { row in
                CheckableRow(
                    state: row.tree.state(of: row.node),
                    isLocked: row.tree.isLocked(row.node),
                    size: row.tree.size(of: row.node),
                    setChecked: { setChecked($0, [row.id]) }
                ) {
                    label(row.tree.payload(of: row.node))
                }
                .tag(row.id)
            }
            footer()
                .selectionDisabled()
        }
        .contextMenu(forSelectionType: String.self) { keys in
            menu(for: keys)
        } primaryAction: { keys in
            preview(keys)
        }
        .onKeyPress(.space) {
            guard !selection.isEmpty else { return .ignored }
            toggle(selection)
            return .handled
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "pP"), phases: .down) { _ in
            guard !urls(for: selection).isEmpty else { return .ignored }
            onProtect(selection)
            return .handled
        }
        .quickLookPreview($previewURL)
    }

    private var rows: [CheckableTreeRow<Payload>] {
        tree.roots.map { CheckableTreeRow(tree: tree, node: $0) }
    }

    @ContentBuilder
    private func menu(for keys: Set<String>) -> some View {
        let urls = urls(for: keys)
        Button("Show in Finder", systemImage: "folder") {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
        .disabled(urls.isEmpty)
        Button("Quick Look", systemImage: "eye") {
            preview(keys)
        }
        .disabled(urls.isEmpty)
        Divider()
        Button("Check", systemImage: "checkmark.square") {
            setChecked(true, keys)
        }
        Button("Uncheck", systemImage: "square") {
            setChecked(false, keys)
        }
        Divider()
        Button("Protect", systemImage: "lock.shield") {
            onProtect(keys)
        }
        .keyboardShortcut("p", modifiers: [])
        .disabled(urls.isEmpty)
    }

    private func ids(for keys: Set<String>) -> [SelectionTree<Payload>.NodeID] {
        keys.compactMap(tree.id(forKey:))
    }

    private func urls(for keys: Set<String>) -> [URL] {
        ids(for: keys).compactMap(tree.url(of:))
    }

    private func setChecked(_ checked: Bool, _ keys: Set<String>) {
        var updated = tree
        for id in ids(for: keys) {
            updated.setChecked(checked, for: id)
        }
        tree = updated
    }

    private func toggle(_ keys: Set<String>) {
        let ids = ids(for: keys).filter { !tree.isLocked($0) }
        let checks = ids.contains { tree.state(of: $0) != .checked }
        var updated = tree
        for id in ids {
            updated.setChecked(checks, for: id)
        }
        tree = updated
    }

    private func preview(_ keys: Set<String>) {
        previewURL = urls(for: keys).first
    }
}

extension CheckableTreeView where Footer == EmptyView {
    init(
        tree: Binding<SelectionTree<Payload>>,
        selection: Binding<Set<String>>,
        onProtect: @escaping (Set<String>) -> Void,
        @ContentBuilder label: @escaping (Payload) -> Label
    ) {
        self.init(tree: tree, selection: selection, onProtect: onProtect, label: label) {
            EmptyView()
        }
    }
}
