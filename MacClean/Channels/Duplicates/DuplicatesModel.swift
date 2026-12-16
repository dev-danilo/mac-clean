import CleanCore
import Foundation
import Observation
import Scanners

private struct GroupItem: Sendable {
    let file: CandidateFile
    let row: DuplicateRow
}

@Observable
final class DuplicatesModel {
    private static let foldersKey = "duplicateFolders"

    var tree = SelectionTree<DuplicateRow>([]) {
        didSet {
            selection = tree.selection
            foundBytes = tree.unlockedSize
        }
    }
    var rowSelection: Set<String> = []
    var session: CleanupSession?
    var mode = DuplicateMode.copies {
        didSet {
            guard mode != oldValue else { return }
            scan()
        }
    }
    var filter = DuplicateFilter.all {
        didSet {
            guard filter != oldValue else { return }
            rebuild()
        }
    }
    var includesDependencies = false {
        didSet {
            guard includesDependencies != oldValue else { return }
            scan()
        }
    }
    private(set) var addedFolders: [URL]
    private(set) var selection = SelectionSummary.empty
    private(set) var foundBytes: UInt64 = 0
    private(set) var isScanning = false
    private(set) var hasScanned = false
    private(set) var scanFailed = false
    var showsError = false
    private(set) var errorMessage: String? {
        didSet { showsError = errorMessage != nil }
    }
    @ObservationIgnored var policy: RemovalPolicy?
    @ObservationIgnored private var groups: [[GroupItem]] = []
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var marks: [DuplicateMode: [String: Bool]] = [:]
    @ObservationIgnored private var treeMode = DuplicateMode.copies

    init() {
        addedFolders = (UserDefaults.standard.stringArray(forKey: Self.foldersKey) ?? [])
            .map { URL(filePath: $0, directoryHint: .isDirectory) }
    }

    var roots: [URL] {
        ["Downloads", "Documents", "Desktop"].map { URL.homeDirectory.appending(path: $0, directoryHint: .isDirectory) }
            + addedFolders
    }

    func scanIfNeeded() {
        guard !hasScanned, scanTask == nil else { return }
        scan()
    }

    func scan() {
        scanTask?.cancel()
        isScanning = true
        scanFailed = false
        groups = []
        rebuild()
        let mode = mode
        let roots = roots
        let includesDependencies = includesDependencies
        let policy = policy
        scanTask = Task {
            let found = await Self.groups(mode: mode, roots: roots, includesDependencies: includesDependencies, policy: policy)
            guard !Task.isCancelled else { return }
            groups = found ?? []
            scanFailed = found == nil
            rebuild()
            isScanning = false
            hasScanned = true
            scanTask = nil
            await MemoryRelief.trim()
        }
    }

    func release() {
        guard session == nil, !isScanning else { return }
        groups = []
        rebuild()
        hasScanned = false
        Task { await MemoryRelief.trim() }
    }

    func add(_ folder: URL) {
        guard !roots.contains(where: { $0.standardizedFileURL == folder.standardizedFileURL }) else { return }
        addedFolders.append(folder)
        saveFolders()
        scan()
    }

    func remove(_ folder: URL) {
        addedFolders.removeAll { $0 == folder }
        saveFolders()
        scan()
    }

    func protect(_ keys: Set<String>, in store: ProtectedItemsStore?) {
        guard let store else { return }
        for url in keys.compactMap(tree.id(forKey:)).compactMap(tree.url(of:)) {
            do {
                try store.protect(url)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        groups = groups.compactMap { group in
            guard let kept = group.first, !store.isProtected(kept.file.url) else { return nil }
            let remaining = group.filter { !store.isProtected($0.file.url) }
            return remaining.count > 1 ? remaining : nil
        }
        rowSelection.subtract(keys)
        rebuild()
    }

    func startCleanup(with services: CleanupServices?) {
        guard let services else { return }
        let chosen = Dictionary(tree.removalRequests.map { ($0.url, $0) }, uniquingKeysWith: { first, _ in first })
        var requests: [RemovalRequest] = []
        var changed = 0
        for group in groups {
            let victims = group.dropFirst().filter { chosen[$0.file.url] != nil }
            guard !victims.isEmpty else { continue }
            guard let kept = group.first, kept.file.isUnchanged else {
                changed += victims.count
                continue
            }
            for victim in victims {
                if victim.file.isUnchanged, let request = chosen[victim.file.url] {
                    requests.append(request)
                } else {
                    changed += 1
                }
            }
        }
        guard changed == 0 else {
            errorMessage = String(localized: "\(changed) files changed after the scan, so nothing was removed. Check the new list.")
            scan()
            return
        }
        let originals = Dictionary(
            groups.flatMap { group in group.dropFirst().map { ($0.file.url, [group[0].file, $0.file]) } },
            uniquingKeysWith: { first, _ in first }
        )
        session = CleanupSession(
            plan: CleanupPlan(requests: requests, destination: .trash, channel: .duplicates) { request in
                originals[request.url]?.allSatisfy(\.isUnchanged) == true
            },
            services: services
        )
    }

    func finishCleanup(_ finished: CleanupSession) {
        guard case .finished(let result) = finished.phase else { return }
        let removed = Set(result.report.entries.filter { $0.outcome == .removed }.map(\.request.url))
        groups = groups.compactMap { group in
            let remaining = group.filter { !removed.contains($0.file.url) }
            return remaining.count > 1 ? remaining : nil
        }
        rowSelection = []
        rebuild()
    }

    private func rebuild() {
        remember()
        treeMode = mode
        let entries = groups.compactMap { group -> SelectionEntry<DuplicateRow>? in
            guard let kept = group.first else { return nil }
            guard mode == .photos || group.contains(where: { filter.accepts(pathExtension: $0.file.url.pathExtension) }) else { return nil }
            let children = group.map { item in
                let key = item.file.url.path(percentEncoded: false)
                let isKept = item.file == kept.file
                return SelectionEntry(
                    key: key,
                    payload: item.row,
                    url: item.file.url,
                    size: item.file.allocatedSize,
                    isChecked: marks[mode]?[key] ?? (mode == .copies && !isKept),
                    isLocked: isKept
                )
            }
            return SelectionEntry(
                key: "group:" + kept.file.url.path(percentEncoded: false),
                payload: .group(name: kept.file.url.lastPathComponent, count: group.count),
                children: children
            )
        }
        tree = SelectionTree(entries)
        rowSelection = rowSelection.filter { tree.id(forKey: $0) != nil }
    }

    private func remember() {
        for group in tree.roots {
            for node in tree.children(of: group) where !tree.isLocked(node) {
                marks[treeMode, default: [:]][tree.key(of: node)] = tree.state(of: node) == .checked
            }
        }
    }

    private func saveFolders() {
        UserDefaults.standard.set(addedFolders.map { $0.path(percentEncoded: false) }, forKey: Self.foldersKey)
    }

    @concurrent
    private nonisolated static func groups(
        mode: DuplicateMode,
        roots: [URL],
        includesDependencies: Bool,
        policy: RemovalPolicy?
    ) async -> [[GroupItem]]? {
        let isVisible: @Sendable (URL) -> Bool = { policy?.screen($0) == nil }
        switch mode {
        case .copies:
            let scanner = DuplicateScanner(roots: roots, includesDependencies: includesDependencies, isVisible: isVisible)
            return try? await scanner.scan().map { group in
                group.files.map { file in
                    GroupItem(file: file, row: .copy(file, isKept: file == group.kept, isClone: group.clones.contains(file.url)))
                }
            }
        case .photos:
            return try? await SimilarPhotoScanner(roots: roots, isVisible: isVisible).scan().map { group in
                group.photos.map { photo in
                    GroupItem(file: photo.file, row: .photo(photo, isKept: photo.file == group.kept.file))
                }
            }
        }
    }
}
