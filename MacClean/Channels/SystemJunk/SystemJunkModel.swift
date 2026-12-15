import CleanCore
import Foundation
import Observation
import Scanners

@Observable
final class SystemJunkModel {
    private static let updateInterval = Duration.milliseconds(150)

    var tree = SelectionTree<JunkRow>([]) {
        didSet {
            selection = tree.selection
            foundBytes = tree.unlockedSize
        }
    }
    var rowSelection: Set<String> = []
    var session: CleanupSession?
    private(set) var selection = SelectionSummary.empty
    private(set) var foundBytes: UInt64 = 0
    private(set) var pending: [JunkCategory] = []
    private(set) var notices: [(category: JunkCategory, notice: JunkNotice)] = []
    private(set) var hasScanned = false
    private(set) var lastScan: (date: Date, duration: Duration)?
    var showsError = false
    private(set) var errorMessage: String? {
        didSet { showsError = errorMessage != nil }
    }
    @ObservationIgnored private var scanTask: Task<Void, Never>?

    var isScanning: Bool {
        !pending.isEmpty
    }

    func scanIfNeeded(services: AppServices) {
        guard !hasScanned, scanTask == nil else { return }
        scan(services: services)
    }

    func scan(services: AppServices) {
        guard scanTask == nil else { return }
        tree = SelectionTree([])
        rowSelection = []
        notices = []
        pending = JunkCategory.allCases
        let openApps = OpenApps.current()
        let policy = services.policy
        scanTask = Task {
            let started = ContinuousClock.now
            let context = await JunkScanContext.current(
                home: .homeDirectory,
                openApps: openApps,
                xcodeCandidates: AppServices.xcodeCandidates(),
                isVisible: { url in policy?.screen(url) == nil }
            )
            let scanner = SystemJunkScanner(locations: JunkLocations(home: .homeDirectory), context: context)
            var waiting: [JunkCategoryResult] = []
            var lastUpdate = ContinuousClock.now - Self.updateInterval
            for await result in scanner.results() {
                waiting.append(result)
                if .now - lastUpdate >= Self.updateInterval {
                    add(waiting)
                    waiting = []
                    lastUpdate = .now
                }
            }
            add(waiting)
            pending = []
            hasScanned = true
            lastScan = (.now, .now - started)
            scanTask = nil
        }
    }

    private func add(_ results: [JunkCategoryResult]) {
        guard !results.isEmpty else { return }
        let arrived = Set(results.map(\.category))
        pending.removeAll(where: arrived.contains)
        notices += results.compactMap { result in result.notice.map { (result.category, $0) } }
        notices.sort { $0.category < $1.category }
        let entries = results.filter { !$0.items.isEmpty }.map { result in
            SelectionEntry(
                key: "category:\(result.category.rawValue)",
                payload: JunkRow.category(result.category),
                children: result.items.map { item in
                    SelectionEntry(
                        key: item.url.path(percentEncoded: false),
                        payload: JunkRow.item(item),
                        url: item.url,
                        size: item.size,
                        isChecked: item.isChecked,
                        isLocked: item.isLocked
                    )
                }
            )
        }
        guard !entries.isEmpty else { return }
        tree = SelectionTree((tree.entries + entries).sorted { Self.category(of: $0) < Self.category(of: $1) })
    }

    func protect(_ keys: Set<String>, in store: ProtectedItemsStore?) {
        guard let store else { return }
        var protected: [SelectionTree<JunkRow>.NodeID] = []
        for id in keys.compactMap(tree.id(forKey:)) {
            guard let url = tree.url(of: id) else { continue }
            do {
                try store.protect(url)
                protected.append(id)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        tree = tree.removing(protected)
        rowSelection.subtract(keys)
    }

    func startCleanup(with services: CleanupServices?) {
        guard let services else { return }
        var trash: [RemovalRequest] = []
        var worktrees: [URL: [RemovalRequest]] = [:]
        var simulators: [RemovalRequest] = []
        for request in tree.removalRequests {
            guard
                let id = tree.id(forKey: request.url.path(percentEncoded: false)),
                case .item(let item) = tree.payload(of: id)
            else { continue }
            switch item.removal {
            case .trash: trash.append(request)
            case .gitWorktree(let commonDirectory): worktrees[commonDirectory, default: []].append(request)
            case .unavailableSimulator: simulators.append(request)
            }
        }
        let worktreeSteps = worktrees.keys.sorted { $0.path < $1.path }.map { directory in
            CleanupStep(route: .gitWorktree(commonDirectory: directory), requests: worktrees[directory] ?? [])
        }
        var exceptions: [LocalizedStringResource] = []
        if !worktreeSteps.isEmpty {
            exceptions.append("Git worktrees are removed by git and don't go to the Trash. Files git ignores, like a local .env, go with them. Their branches stay in the repository.")
        }
        if !simulators.isEmpty {
            exceptions.append("Unavailable simulators are deleted by Xcode and don't go to the Trash.")
        }
        let plan = CleanupPlan(
            steps: [CleanupStep(route: .trash, requests: trash)] + worktreeSteps
                + [CleanupStep(route: .unavailableSimulators, requests: simulators)],
            channel: .systemJunk,
            exceptions: exceptions
        )
        session = CleanupSession(plan: plan, services: services)
    }

    func finishCleanup(_ finished: CleanupSession) {
        guard case .finished(let result) = finished.phase else { return }
        tree = tree.removingItems(at: result.report.entries.filter { $0.outcome == .removed }.map(\.request.url))
        rowSelection = []
    }

    private static func category(of entry: SelectionEntry<JunkRow>) -> JunkCategory {
        if case .category(let category) = entry.payload {
            return category
        }
        return .buildArtifacts
    }
}
