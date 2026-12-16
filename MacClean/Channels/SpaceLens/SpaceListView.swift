import AppKit
import CleanCore
import FileWalker
import Scanners
import QuickLook
import SwiftUI

struct SpaceListView: View {
    let model: SpaceLensModel
    let map: SpaceMap

    @Environment(AppServices.self) private var services
    @State private var selection: String?
    @State private var previewURL: URL?

    var body: some View {
        List(selection: $selection) {
            ForEach(Array(map.focus.children.enumerated()), id: \.element.id) { index, entry in
                row(entry, branch: index)
                    .tag(entry.name)
            }
            if map.focus.omittedCount > 0 {
                LabeledContent {
                    Text(bytes: map.focus.omittedSize)
                } label: {
                    Text("\(map.focus.omittedCount) smaller items")
                }
                .foregroundStyle(.secondary)
                .selectionDisabled()
            }
        }
        .contextMenu(forSelectionType: String.self) { names in
            if let name = names.first {
                menu(for: name)
            }
        } primaryAction: { names in
            names.first.map(enter)
        }
        .onKeyPress(.rightArrow) {
            guard let selection else { return .ignored }
            enter(selection)
            return .handled
        }
        .onKeyPress(.leftArrow) {
            guard !map.trail.isEmpty else { return .ignored }
            model.open(Array(map.trail.dropLast()))
            return .handled
        }
        .onKeyPress(.space) {
            guard let selection, let entry = entry(named: selection), !model.isScanning else { return .ignored }
            let trail = map.trail + [selection]
            model.setMarked(!model.marks.contains(trail), trail, size: entry.size, policy: services.policy)
            return .handled
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "pP"), phases: .down) { _ in
            guard let selection else { return .ignored }
            model.protect(map.trail + [selection], in: services.protectedItems)
            return .handled
        }
        .quickLookPreview($previewURL)
    }

    private func row(_ entry: SpaceMap.Entry, branch: Int) -> some View {
        let trail = map.trail + [entry.name]
        let covered = model.marks.isInsideMarked(trail)
        let locked = model.isLocked(trail, policy: services.policy)
        let share = Double(entry.size) / Double(max(1, map.focus.size))
        return HStack {
            CheckBox(
                state: covered || model.marks.contains(trail) ? .checked : .unchecked,
                isLocked: locked || covered || model.isScanning
            ) {
                model.setMarked($0, trail, size: entry.size, policy: services.policy)
            }
            Circle()
                .fill(SunburstRings.color(branch: branch, ring: 0))
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Image(systemName: icon(for: entry, isLocked: locked))
                .foregroundStyle(.secondary)
                .accessibilityLabel(locked ? Text("Protected") : entry.isDirectory ? Text("Folder") : Text("File"))
            Text(verbatim: entry.name)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 8)
            Text(share, format: .percent.precision(.fractionLength(0)))
                .foregroundStyle(.secondary)
            Text(bytes: entry.size)
                .frame(minWidth: 70, alignment: .trailing)
        }
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }

    private func icon(for entry: SpaceMap.Entry, isLocked: Bool) -> String {
        if entry.isInaccessible {
            "eye.slash"
        } else if isLocked {
            "lock"
        } else if entry.isPackage {
            "shippingbox"
        } else {
            entry.isDirectory ? "folder" : "doc"
        }
    }

    @ViewBuilder
    private func menu(for name: String) -> some View {
        let url = model.url(of: map.trail + [name])
        Button("Show in Finder", systemImage: "folder") {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
        Button("Quick Look", systemImage: "eye") {
            previewURL = url
        }
        Divider()
        Button("Protect", systemImage: "lock.shield") {
            model.protect(map.trail + [name], in: services.protectedItems)
        }
    }

    private func entry(named name: String) -> SpaceMap.Entry? {
        map.focus.children.first { $0.name == name }
    }

    private func enter(_ name: String) {
        guard let entry = entry(named: name), entry.isDirectory, !entry.isPackage else { return }
        selection = nil
        model.open(map.trail + [name])
    }
}
