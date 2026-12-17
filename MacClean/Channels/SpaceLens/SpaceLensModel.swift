import CleanCore
import FileWalker
import Foundation
import Observation
import Scanners
import Synchronization

nonisolated final class SpaceFocus: Sendable {
    private let trail = Mutex<[String]>([])

    var current: [String] {
        get { trail.withLock { $0 } }
        set { trail.withLock { $0 = newValue } }
    }
}

@Observable
final class SpaceLensModel {
    static let releaseDelay = Duration.seconds(60)

    private(set) var volumes = [ScanVolume(url: URL.homeDirectory, name: "Home", isHome: true)]
    var volume = ScanVolume(url: URL.homeDirectory, name: "Home", isHome: true) {
        didSet {
            guard volume != oldValue else { return }
            scan()
        }
    }
    private(set) var map: SpaceMap?
    private(set) var layout: SunburstLayout?
    private(set) var marks = SpaceMarks()
    private(set) var locked: Set<String> = []
    @ObservationIgnored private var policy: RemovalPolicy?
    @ObservationIgnored private var identities: [[String]: ItemIdentity] = [:]
    @ObservationIgnored private var rootIdentity: ItemIdentity?
    private(set) var isScanning = false
    private(set) var lastScan: (date: Date, duration: Duration)?
    private(set) var failedRoot: URL?
    var session: CleanupSession?
    var showsError = false
    private(set) var errorMessage: String? {
        didSet { showsError = errorMessage != nil }
    }
    @ObservationIgnored private var tree: SpaceTree?
    @ObservationIgnored private var focus = SpaceFocus()
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var releaseTask: Task<Void, Never>?

    var rootURL: URL {
        volume.url
    }

    var selection: SelectionSummary {
        SelectionSummary(bytes: marks.bytes, count: marks.count)
    }

    func url(of trail: [String]) -> URL {
        trail.reduce(rootURL) { $0.appending(path: $1) }
    }

    func appear(policy: RemovalPolicy?) {
        self.policy = policy
        releaseTask?.cancel()
        releaseTask = nil
        refreshVolumes()
        if map == nil && scanTask == nil && failedRoot == nil {
            scan()
        }
    }

    func scheduleRelease() {
        releaseTask?.cancel()
        releaseTask = Task {
            try? await Task.sleep(for: Self.releaseDelay)
            await scanTask?.value
            guard !Task.isCancelled, session == nil else { return }
            clear()
            await MemoryRelief.trim()
        }
    }

    func choose(folder: URL) {
        let chosen = ScanVolume(url: folder, name: folder.lastPathComponent, isHome: false)
        if !volumes.contains(chosen) {
            volumes.append(chosen)
        }
        volume = chosen
    }

    func scan() {
        scanTask?.cancel()
        clear()
        isScanning = true
        let root = volume.url
        let focus = focus
        rootIdentity = ItemIdentity(of: root)
        scanTask = Task {
            let started = ContinuousClock.now
            let (partials, continuation) = AsyncStream.makeStream(of: SpaceMap.self, bufferingPolicy: .bufferingNewest(1))
            async let result = Self.walk(root, focus: focus, reporting: continuation)
            for await partial in partials where !Task.isCancelled && partial.trail == focus.current {
                show(partial)
            }
            let scanned = await result
            guard !Task.isCancelled else { return }
            isScanning = false
            scanTask = nil
            if let scanned, !scanned.isInaccessible(scanned.rootID) {
                tree = scanned
                show(scanned.map(at: focus.current))
                lastScan = (.now, .now - started)
                ScanLog.record(.spaceLens)
            } else {
                map = nil
                layout = nil
                failedRoot = root
            }
            await MemoryRelief.trim()
        }
    }

    func open(_ trail: [String]) {
        focus.current = trail
        if let tree {
            show(tree.map(at: trail))
        }
    }

    func setMarked(_ marked: Bool, _ trail: [String], size: UInt64) {
        guard marked else {
            marks.unmark(trail)
            return
        }
        guard let policy, policy.screen(url(of: trail)) == nil, let identity = ItemIdentity(of: url(of: trail)),
              rootIdentity.map(identity.isOnSameVolume) == true
        else { return }
        identities[trail] = identity
        marks.mark(trail, size: size)
    }

    func protect(_ trail: [String], in store: ProtectedItemsStore?) {
        guard let store else { return }
        do {
            try store.protect(url(of: trail))
            for marked in marks.trails where marked.starts(with: trail) || trail.starts(with: marked) {
                marks.unmark(marked)
            }
            refreshLocked()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func startCleanup(with services: CleanupServices?) {
        guard let services, !isScanning else { return }
        let replaced = marks.trails.filter { ItemIdentity(of: url(of: $0)) != identities[$0] }
        guard replaced.isEmpty else {
            for trail in replaced {
                marks.unmark(trail)
            }
            errorMessage = String(localized: "Some marked items changed since the scan. Scan again before removing.")
            return
        }
        let requests = marks.trails.map { RemovalRequest(url: url(of: $0), allocatedSize: marks.size(of: $0) ?? 0) }
        session = CleanupSession(
            plan: CleanupPlan(requests: requests, destination: .trash, channel: .spaceLens),
            services: services
        )
    }

    func finishCleanup(_ finished: CleanupSession) {
        guard case .finished(let result) = finished.phase, let tree else { return }
        let removed = Set(result.report.entries.filter { $0.outcome == .removed }.map(\.request.url))
        for trail in marks.trails where removed.contains(url(of: trail)) {
            tree.remove(at: trail)
            marks.unmark(trail)
        }
        show(tree.map(at: focus.current))
    }

    private func refreshVolumes() {
        let chosen = volumes.filter { !$0.isHome && FileManager.default.fileExists(atPath: $0.url.path(percentEncoded: false)) }
        let available = ScanVolume.available()
        volumes = available + chosen.filter { folder in !available.contains { $0.url == folder.url } }
        if !volumes.contains(volume) {
            volume = volumes[0]
        }
    }

    private func clear() {
        tree = nil
        map = nil
        layout = nil
        marks = SpaceMarks()
        identities = [:]
        locked = []
        focus = SpaceFocus()
        lastScan = nil
        failedRoot = nil
    }

    private func show(_ map: SpaceMap) {
        self.map = map
        layout = SunburstLayout(map: map)
        focus.current = map.trail
        refreshLocked()
    }

    private func refreshLocked() {
        guard let map else { return }
        locked = Set(map.focus.children.map(\.name).filter { name in
            policy.map { $0.screen(url(of: map.trail + [name])) != nil } ?? true
        })
    }

    @concurrent
    private nonisolated static func walk(
        _ root: URL,
        focus: SpaceFocus,
        reporting continuation: AsyncStream<SpaceMap>.Continuation
    ) async -> SpaceTree? {
        defer { continuation.finish() }
        let walker = FileWalker(options: WalkOptions(packageExtensions: WalkOptions.defaultPackageExtensions))
        return try? await walker.spaceTree(of: root, focus: { focus.current }, partial: { continuation.yield($0) })
    }
}
