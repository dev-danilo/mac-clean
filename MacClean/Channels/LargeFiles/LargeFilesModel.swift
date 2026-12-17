import CleanCore
import Foundation
import Observation
import Scanners

@Observable
final class LargeFilesModel {
    var tree = SelectionTree<LargeFile>([]) {
        didSet {
            selection = tree.selection
            foundBytes = tree.unlockedSize
        }
    }
    var rowSelection: Set<String> = []
    var session: CleanupSession?
    var filter = LargeFileFilter() {
        didSet {
            guard filter != oldValue else { return }
            applyFilter()
        }
    }
    var volume = ScanVolume(url: URL.homeDirectory, name: "Home", isHome: true) {
        didSet {
            guard volume != oldValue else { return }
            scan()
        }
    }
    private(set) var volumes = [ScanVolume(url: URL.homeDirectory, name: "Home", isHome: true)]
    private(set) var selection = SelectionSummary.empty
    private(set) var foundBytes: UInt64 = 0
    private(set) var isScanning = false
    private(set) var hasScanned = false
    private(set) var scanFailed = false
    private(set) var lastScan: (date: Date, duration: Duration)?
    var showsError = false
    private(set) var errorMessage: String? {
        didSet { showsError = errorMessage != nil }
    }
    @ObservationIgnored var policy: RemovalPolicy?
    @ObservationIgnored private var scanned: [LargeFile] = []
    @ObservationIgnored private var scanTask: Task<Void, Never>?

    func scanIfNeeded() {
        guard !hasScanned, scanTask == nil else { return }
        scan()
    }

    func release() {
        guard session == nil, !isScanning else { return }
        scanned = []
        tree = SelectionTree([])
        rowSelection = []
        hasScanned = false
        Task { await MemoryRelief.trim() }
    }

    func refreshVolumes() {
        volumes = ScanVolume.available()
        if !volumes.contains(volume) {
            volume = volumes[0]
        }
    }

    func scan() {
        scanTask?.cancel()
        isScanning = true
        tree = SelectionTree([])
        rowSelection = []
        scanFailed = false
        let volume = volume
        let policy = policy
        scanTask = Task {
            let started = ContinuousClock.now
            let files = await Self.files(in: volume, policy: policy)
            guard !Task.isCancelled else { return }
            scanned = files ?? []
            scanFailed = files == nil
            applyFilter(keeping: [])
            lastScan = (.now, .now - started)
            isScanning = false
            hasScanned = true
            ScanLog.record(.largeAndOld)
            scanTask = nil
            await MemoryRelief.trim()
        }
    }

    func protect(_ keys: Set<String>, in store: ProtectedItemsStore?) {
        guard let store else { return }
        if let failure = tree.protect(keys, in: store) {
            errorMessage = failure
        }
        scanned.removeAll { store.isProtected($0.url) }
        rowSelection.subtract(keys)
    }

    func startCleanup(with services: CleanupServices?) {
        guard let services else { return }
        session = CleanupSession(
            plan: CleanupPlan(requests: tree.removalRequests, destination: .trash, channel: .largeAndOld),
            services: services
        )
    }

    func finishCleanup(_ finished: CleanupSession) {
        guard case .finished(let result) = finished.phase else { return }
        let removed = Set(result.report.entries.filter { $0.outcome == .removed }.map(\.request.url))
        scanned.removeAll { removed.contains($0.url) }
        tree = tree.removingItems(at: removed)
        rowSelection = []
    }

    private func applyFilter() {
        applyFilter(keeping: Set(tree.removalRequests.map { $0.url.path(percentEncoded: false) }))
    }

    private func applyFilter(keeping checked: Set<String>) {
        let entries = filter.apply(to: scanned).map { file in
            let key = file.url.path(percentEncoded: false)
            return SelectionEntry(key: key, payload: file, url: file.url, size: file.size, isChecked: checked.contains(key))
        }
        tree = SelectionTree(entries)
        rowSelection = rowSelection.filter { tree.id(forKey: $0) != nil }
    }

    @concurrent
    private nonisolated static func files(in volume: ScanVolume, policy: RemovalPolicy?) async -> [LargeFile]? {
        let scanner = volume.isHome
            ? LargeFileScanner.homeScanner(home: volume.url)
            : LargeFileScanner(root: volume.url)
        return try? await scanner.scan().files.filter { policy?.screen($0.url) == nil }
    }
}
