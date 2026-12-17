import AppKit
import CleanCore
import Foundation
import Scanners

final class BackgroundAgent {
    private static let checkInterval: TimeInterval = 60 * 60
    private static let launchDelay = Duration.seconds(60)

    private let window: MainWindowController
    private let menuBar: MenuBarModel
    private var activity: NSBackgroundActivityScheduler?
    private var mountObservers: [any NSObjectProtocol] = []
    private var diskScans: [URL: Task<Void, Never>] = [:]
    private var isWorking = false

    init(window: MainWindowController, menuBar: MenuBarModel) {
        self.window = window
        self.menuBar = menuBar
    }

    func start() {
        let activity = NSBackgroundActivityScheduler(identifier: "\(AppServices.bundleIdentifier).schedule")
        activity.repeats = true
        activity.interval = Self.checkInterval
        activity.tolerance = Self.checkInterval / 4
        activity.qualityOfService = .utility
        activity.schedule { @Sendable [weak self] completion in
            Task { @MainActor in
                await self?.check()
                completion(.finished)
            }
        }
        self.activity = activity
        mountObservers = [
            observeVolumes(NSWorkspace.didMountNotification) { $0.mounted($1) },
            observeVolumes(NSWorkspace.willUnmountNotification) { $0.diskScans[$1.standardizedFileURL]?.cancel() }
        ]
        Task {
            try? await Task.sleep(for: Self.launchDelay)
            await check()
        }
    }

    private func observeVolumes(
        _ name: Notification.Name,
        perform: @escaping @MainActor @Sendable (BackgroundAgent, URL) -> Void
    ) -> any NSObjectProtocol {
        NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
            guard let url = notification.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                perform(self, url)
            }
        }
    }

    private func check() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        await runScheduledScan()
        await alertAboutUpdates()
    }

    private func runScheduledScan() async {
        let store = UserDefaults.standard
        guard store.bool(forKey: PreferenceKey.scheduledScan) else { return }
        guard let reference = store.object(forKey: PreferenceKey.scanReference) as? Double else {
            ScheduleSettings.restart()
            return
        }
        let decision = ScheduleSettings.schedule().decision(
            now: .now,
            reference: Date(timeIntervalSinceReferenceDate: reference),
            power: .current,
            calendar: .current
        )
        guard decision == .run else { return }
        ScheduleSettings.restart()

        let junk = SystemJunkModel()
        let home = HomeModel(junk: junk, leftovers: LeftoversModel())
        home.scan(services: window.services)
        await home.waitForScan()
        let found = home.foundBytes
        let report = await cleanIfAllowed()
        await announce(found: found, report: report)
        await MemoryRelief.trim()
    }

    private func cleanIfAllowed() async -> CleanupReport? {
        guard mayClean else { return nil }
        let requests = await unattendedRequests()
        guard !requests.isEmpty, mayClean, let services = window.services.cleanup else { return nil }
        let session = CleanupSession(
            plan: CleanupPlan(requests: requests, destination: .trash, channel: .systemJunk),
            services: services
        )
        session.start()
        await session.waitUntilDone()
        guard case .finished(let result) = session.phase else { return nil }
        let removed = result.report.entries.filter { $0.outcome == .removed }.map(\.request)
        let report = CleanupReport(
            date: .now,
            paths: removed.map { $0.url.path(percentEncoded: false) },
            bytes: result.trashedBytes
        )
        guard !removed.isEmpty else { return nil }
        report.save()
        return report
    }

    private var mayClean: Bool {
        let store = UserDefaults.standard
        return store.bool(forKey: PreferenceKey.autoCleanup)
            && store.bool(forKey: PreferenceKey.autoCleanupAccepted)
            && window.models?.isBusy != true
            && menuBar.session == nil
            && menuBar.scanning == nil
    }

    private func unattendedRequests() async -> [RemovalRequest] {
        let policy = window.services.policy
        let context = await JunkScanContext.current(
            home: .homeDirectory,
            openApps: OpenApps.current(),
            xcodeCandidates: AppServices.xcodeCandidates(),
            isVisible: { url in policy?.screen(url) == nil }
        )
        let scanner = SystemJunkScanner(locations: JunkLocations(home: .homeDirectory), context: context)
        return await scanner.unattendedItems { await OpenApps.current() }.map { RemovalRequest(url: $0.url, allocatedSize: $0.size) }
    }

    private func announce(found: UInt64, report: CleanupReport?) async {
        let minimum = UInt64(max(0, UserDefaults.standard.integer(forKey: PreferenceKey.scanMinimumBytes)))
        guard found >= minimum else { return }
        let body: LocalizedStringResource = if let report {
            "\(Int64(clamping: report.bytes), format: .byteCount(style: .file)) moved to the Trash. The space is freed when you empty it."
        } else {
            "\(Int64(clamping: found), format: .byteCount(style: .file)) of junk found. Nothing was removed."
        }
        await AlertCenter.shared.post(
            "scheduled-scan",
            title: report == nil ? "Scheduled scan" : "Automatic cleanup finished",
            body: body,
            opening: .channel(.home)
        )
    }

    private func alertAboutUpdates() async {
        let store = UserDefaults.standard
        let last = store.object(forKey: PreferenceKey.lastUpdateAlertCheck) as? Date
        guard store.bool(forKey: PreferenceKey.updateAlerts),
              DailyLimit.allows(now: .now, last: last, calendar: .current)
        else { return }
        store.set(Date.now, forKey: PreferenceKey.lastUpdateAlertCheck)
        let count = await UpdaterModel.availableCount()
        await MemoryRelief.trim()
        guard count > 0 else { return }
        await AlertCenter.shared.post(
            "app-updates",
            title: "App updates available",
            body: "Apps with a new version: \(count)",
            opening: .channel(.appUpdater)
        )
    }

    private func mounted(_ url: URL) {
        guard UserDefaults.standard.bool(forKey: PreferenceKey.diskAlerts) else { return }
        let policy = window.services.policy
        diskScans[url.standardizedFileURL] = Task {
            let volumes = await DiskVolume.current()
            guard let volume = volumes.first(where: { $0.url.standardizedFileURL == url.standardizedFileURL }),
                  volume.access == .cleanable,
                  let junk = try? await DiskJunkScanner(root: volume.url, isVisible: { policy?.screen($0) == nil }).scan(),
                  junk.totalBytes > 0
            else { return }
            await AlertCenter.shared.post(
                "disk-junk",
                title: "Junk on a connected disk",
                body: "“\(volume.name)” has \(Int64(clamping: junk.totalBytes), format: .byteCount(style: .file)) of junk.",
                opening: .channel(.disks)
            )
        }
    }
}
