import AppKit
import CleanCore
import Foundation
import Observation
import Scanners

@Observable
final class LeftoversModel {
    var tree = SelectionTree<LeftoverRow>([]) {
        didSet {
            selection = tree.selection
            foundBytes = tree.unlockedSize
        }
    }
    var rowSelection: Set<String> = []
    var session: CleanupSession?
    private(set) var selection = SelectionSummary.empty
    private(set) var foundBytes: UInt64 = 0
    private(set) var isScanning = false
    private(set) var hasScanned = false
    var showsError = false
    private(set) var errorMessage: String? {
        didSet { showsError = errorMessage != nil }
    }
    @ObservationIgnored private var scanTask: Task<Void, Never>?

    func waitForScan() async {
        await scanTask?.value
    }

    func scanIfNeeded(services: AppServices) {
        guard !hasScanned, scanTask == nil else { return }
        scan(services: services)
    }

    func scan(services: AppServices) {
        guard scanTask == nil else { return }
        isScanning = true
        let policy = services.policy
        scanTask = Task {
            let others = await SpotlightApps.onOtherVolumes()
            let groups = await Self.orphans(otherApps: others, policy: policy)
            tree = SelectionTree(groups.map(Self.entry))
            rowSelection = []
            isScanning = false
            hasScanned = true
            ScanLog.record(.leftovers)
            scanTask = nil
            await MemoryRelief.trim()
        }
    }

    func protect(_ keys: Set<String>, in store: ProtectedItemsStore?) {
        guard let store else { return }
        if let failure = tree.protect(keys, in: store) {
            errorMessage = failure
        }
        rowSelection.subtract(keys)
    }

    func startCleanup(with services: CleanupServices?) {
        guard let services else { return }
        session = CleanupSession(
            plan: CleanupPlan(requests: tree.removalRequests, destination: .trash, channel: .leftovers),
            services: services
        )
    }

    func finishCleanup(_ finished: CleanupSession) {
        guard case .finished(let result) = finished.phase else { return }
        tree = tree.removingItems(at: result.report.entries.filter { $0.outcome == .removed }.map(\.request.url))
        rowSelection = []
    }

    private static func entry(for group: OrphanGroup) -> SelectionEntry<LeftoverRow> {
        SelectionEntry(
            key: "app:\(group.bundleIdentifier)",
            payload: .orphanGroup(name: group.name, bundleIdentifier: group.bundleIdentifier),
            children: group.leftovers.map { leftover in
                SelectionEntry(
                    key: leftover.url.path(percentEncoded: false),
                    payload: .leftover(leftover),
                    url: leftover.url,
                    size: leftover.size
                )
            }
        )
    }

    @concurrent
    private nonisolated static func orphans(otherApps: [URL], policy: RemovalPolicy?) async -> [OrphanGroup] {
        let home = URL.homeDirectory
        let installed = AppInventory(folders: AppInventory.standardFolders(home: home), extraApps: otherApps).scanWithSignatures()
        let scanner = LeftoverScanner(
            home: home,
            ownIdentifier: AppServices.bundleIdentifier,
            isVisible: { policy?.screen($0) == nil },
            isKnownApp: { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }
        )
        return await scanner.orphans(installed: installed)
    }
}
