import CleanCore
import Foundation
import Observation

@Observable
final class ExampleChannelModel {
    var tree = SelectionTree<ExampleItem>([]) {
        didSet { selection = tree.selection }
    }
    var rowSelection: Set<String> = []
    var destination = ExampleDestination.trash
    var session: CleanupSession?
    private(set) var selection = SelectionSummary.empty
    private(set) var isScanning = false
    private(set) var hasScanned = false
    var showsError = false
    private(set) var errorMessage: String? {
        didSet { showsError = errorMessage != nil }
    }
    private var addedPaths: [URL] = []

    func scanIfNeeded(protectedItems: ProtectedItemsStore?) async {
        guard !hasScanned else { return }
        await scan(protectedItems: protectedItems)
    }

    func scan(protectedItems: ProtectedItemsStore?) async {
        guard !isScanning else { return }
        isScanning = true
        defer { isScanning = false }
        do {
            try await ExampleFixture.create()
        } catch {
            errorMessage = error.localizedDescription
        }
        tree = SelectionTree(await ExampleFixture.entries(added: addedPaths, protectedItems: protectedItems))
        rowSelection = []
        hasScanned = true
    }

    func add(path: String, protectedItems: ProtectedItemsStore?) async {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let expanded = trimmed.hasPrefix("~") ? URL.homeDirectory.path(percentEncoded: false) + trimmed.dropFirst() : trimmed
        addedPaths.append(URL(filePath: expanded))
        await scan(protectedItems: protectedItems)
    }

    func protect(_ keys: Set<String>, in store: ProtectedItemsStore?) {
        guard let store else { return }
        var protected: [SelectionTree<ExampleItem>.NodeID] = []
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
        let plan = CleanupPlan(
            requests: tree.removalRequests,
            destination: destination.plan,
            channel: nil,
            exceptions: destination == .permanent ? ["Only items in the Trash or on an external disk can be deleted permanently."] : []
        )
        session = CleanupSession(plan: plan, services: services)
    }

    func finishCleanup(_ finished: CleanupSession) {
        guard case .finished(let result) = finished.phase else { return }
        let removed = result.report.entries.filter { $0.outcome == .removed }.map(\.request.url)
        tree = tree.removingItems(at: removed)
        addedPaths.removeAll { url in removed.contains(url) }
        rowSelection = []
    }
}
