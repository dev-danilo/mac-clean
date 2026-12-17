import CleanCore
import Foundation
import Observation
import Scanners

@Observable
final class TrashModel {
    private(set) var items: [TrashItem] = []
    private(set) var needsFullDiskAccess = false
    private(set) var scanFailed = false
    private(set) var isScanning = false
    private(set) var hasScanned = false
    var session: CleanupSession?
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var generation = 0

    var totalBytes: UInt64 {
        items.lazy.map(\.size).reduce(0, &+)
    }

    var summary: SelectionSummary {
        SelectionSummary(bytes: totalBytes, count: items.count)
    }

    func scanIfNeeded() {
        guard !hasScanned, scanTask == nil else { return }
        scan()
    }

    func waitForScan() async {
        await scanTask?.value
    }

    func release() {
        guard session == nil, !isScanning else { return }
        items = []
        hasScanned = false
        Task { await MemoryRelief.trim() }
    }

    func scan() {
        scanTask?.cancel()
        generation += 1
        let current = generation
        isScanning = true
        scanTask = Task {
            let listing = await TrashScanner(trash: AppServices.userTrash).scan()
            guard current == generation else { return }
            scanFailed = false
            switch listing {
            case .items(let found):
                items = found
                needsFullDiskAccess = false
            case .needsFullDiskAccess:
                items = []
                needsFullDiskAccess = true
            case .unreadable:
                items = []
                needsFullDiskAccess = false
                scanFailed = true
            }
            isScanning = false
            hasScanned = true
            ScanLog.record(.trash)
            scanTask = nil
            await MemoryRelief.trim()
        }
    }

    func startCleanup(with services: CleanupServices?) {
        guard let services, !items.isEmpty else { return }
        let requests = items.map { RemovalRequest(url: $0.url, allocatedSize: $0.size) }
        session = CleanupSession(
            plan: CleanupPlan(requests: requests, destination: .permanent(.trashContents), channel: .trash),
            services: services
        )
    }

    func finishCleanup(_ finished: CleanupSession) {
        guard case .finished = finished.phase else { return }
        scan()
    }
}
