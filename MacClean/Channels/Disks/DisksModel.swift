import AppKit
import CleanCore
import Foundation
import Observation
import Scanners
import SystemTools

struct DiskJunkState {
    var junk: DiskJunk?
    var failed = false
}

struct BlockedDisk: Identifiable {
    let volume: DiskVolume
    let blockers: [VolumeBlocker]

    var id: URL { volume.id }

    var names: String {
        blockers.map(\.name).formatted(.list(type: .and))
    }
}

@Observable
final class DisksModel {
    private static let quitTimeout = Duration.seconds(10)

    private(set) var volumes: [DiskVolume] = []
    private(set) var states: [URL: DiskJunkState] = [:]
    private(set) var ejecting: Set<URL> = []
    var session: CleanupSession?
    var blocked: BlockedDisk?
    var showsError = false
    private(set) var errorMessage: String? {
        didSet { showsError = errorMessage != nil }
    }
    @ObservationIgnored var policy: RemovalPolicy?
    @ObservationIgnored private var tasks: [URL: Task<Void, Never>] = [:]
    @ObservationIgnored private var cleaned: DiskVolume?

    var foundBytes: UInt64 {
        states.values.reduce(0) { $0 &+ ($1.junk?.totalBytes ?? 0) }
    }

    func isScanning(_ volume: DiskVolume) -> Bool {
        tasks[volume.id] != nil
    }

    func refresh() {
        volumes = DiskVolume.mounted()
        let present = Set(volumes.map(\.id))
        for id in Set(states.keys).union(tasks.keys).subtracting(present) {
            forget(id)
        }
        for volume in volumes where volume.access == .cleanable && states[volume.id] == nil {
            scan(volume)
        }
    }

    func rescan() {
        for id in Array(states.keys) {
            forget(id)
        }
        refresh()
    }

    func release() {
        guard session == nil, blocked == nil, ejecting.isEmpty else { return }
        for id in Array(states.keys) {
            forget(id)
        }
        Task { await MemoryRelief.trim() }
    }

    func scan(_ volume: DiskVolume) {
        tasks[volume.id]?.cancel()
        states[volume.id] = DiskJunkState()
        let policy = policy
        tasks[volume.id] = Task {
            let junk = try? await DiskJunkScanner(root: volume.url, isVisible: { policy?.screen($0) == nil }).scan()
            guard !Task.isCancelled else { return }
            states[volume.id] = DiskJunkState(junk: junk, failed: junk == nil)
            tasks[volume.id] = nil
            await MemoryRelief.trim()
        }
    }

    func startCleanup(of volume: DiskVolume, with services: CleanupServices?) {
        guard let services, let junk = states[volume.id]?.junk, !junk.items.isEmpty else { return }
        guard DiskVolume.mounted().contains(where: { $0.id == volume.id && $0.uuid == volume.uuid }) else {
            rescan()
            return
        }
        cleaned = volume
        session = CleanupSession(
            plan: CleanupPlan(
                requests: junk.items.map { RemovalRequest(url: $0.url, allocatedSize: $0.size) },
                destination: .permanent(.externalVolumeJunk),
                channel: .disks,
                exceptions: ["Deleted for good: in the Trash of the same disk, nothing would be freed."]
            ),
            services: services
        )
    }

    func finishCleanup() {
        guard let cleaned else { return }
        self.cleaned = nil
        refresh()
        if volumes.contains(cleaned) || volumes.contains(where: { $0.id == cleaned.id }) {
            scan(cleaned)
        }
    }

    func eject(_ volume: DiskVolume) async {
        guard !ejecting.contains(volume.id) else { return }
        ejecting.insert(volume.id)
        defer { ejecting.remove(volume.id) }
        await stopScanning(volume.id)
        let outcome = await VolumeEjector().eject(volume.url)
        finishEject(volume, with: outcome)
    }

    func quitAndEject(_ disk: BlockedDisk) async {
        blocked = nil
        let volume = disk.volume
        guard !ejecting.contains(volume.id) else { return }
        ejecting.insert(volume.id)
        defer { ejecting.remove(volume.id) }
        let apps = disk.blockers.compactMap { Self.application($0) }
        apps.forEach { $0.terminate() }
        let deadline = ContinuousClock.now + Self.quitTimeout
        while apps.contains(where: { !$0.isTerminated }), ContinuousClock.now < deadline {
            do {
                try await Task.sleep(for: .milliseconds(250))
            } catch {
                return
            }
        }
        await stopScanning(volume.id)
        switch await VolumeEjector().eject(volume.url) {
        case .busy(let blockers):
            let names = BlockedDisk(volume: volume, blockers: blockers).names
            errorMessage = String(localized: "“\(volume.name)” stays mounted: \(names) didn't close.")
            refresh()
        case let outcome:
            finishEject(volume, with: outcome)
        }
    }

    func canQuit(_ disk: BlockedDisk) -> Bool {
        disk.blockers.contains { Self.application($0) != nil }
    }

    private func finishEject(_ volume: DiskVolume, with outcome: EjectOutcome) {
        switch outcome {
        case .ejected:
            forget(volume.id)
        case .busy(let blockers):
            blocked = BlockedDisk(volume: volume, blockers: blockers)
        case .failed(let message):
            errorMessage = message
        }
        refresh()
    }

    private func stopScanning(_ id: URL) async {
        guard let task = tasks[id] else { return }
        task.cancel()
        await task.value
        tasks[id] = nil
        states[id] = nil
    }

    private func forget(_ id: URL) {
        tasks[id]?.cancel()
        tasks[id] = nil
        states[id] = nil
    }

    private static func application(_ blocker: VolumeBlocker) -> NSRunningApplication? {
        guard let app = NSRunningApplication(processIdentifier: blocker.processIdentifier),
              app.activationPolicy != .prohibited,
              app.bundleIdentifier != "com.apple.finder"
        else { return nil }
        return app
    }
}
