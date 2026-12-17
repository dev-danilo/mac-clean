import AppKit
import CleanCore
import Observation
import SystemMonitor
import SystemTools

struct RunningAppMemory: Identifiable, Equatable {
    let id: pid_t
    let name: String
    let icon: NSImage?
    let bytes: UInt64
}

enum QuickCleanup: Equatable {
    case junk
    case trash
}

enum QuickNotice: Equatable {
    case noJunk
    case emptyTrash
    case trashNeedsFullDiskAccess
    case trashUnreadable
    case unavailable
}

@Observable
final class MenuBarModel {
    private static let appLimit = 6

    private(set) var sample: MonitorSample?
    private(set) var apps: [RunningAppMemory] = []
    private(set) var volume: BootVolume?
    private(set) var freedBytes: UInt64 = 0
    private(set) var scanning: QuickCleanup?
    private(set) var notice: QuickNotice?
    private(set) var junk: SystemJunkModel?
    private(set) var trash: TrashModel?
    var holdsAppOrder = false
    let tuneUp = TuneUpModel()
    let keepAwake = KeepAwake()
    let screenCleaner = ScreenCleaner()

    @ObservationIgnored private let monitor = SystemMonitor()

    var session: CleanupSession? {
        junk?.session ?? trash?.session
    }

    var cleanup: QuickCleanup? {
        junk?.session != nil ? .junk : trash?.session != nil ? .trash : nil
    }

    func observe(services: AppServices) async {
        refreshTotals(services: services)
        volume = await BootVolume.read()
        for await next in await monitor.samples() {
            sample = next
            show(Self.measured(await monitor.processes()))
        }
    }

    func panelClosed(services: AppServices) {
        sample = nil
        apps = []
        holdsAppOrder = false
        if session?.phase == .confirming {
            _ = closeCleanup(services: services)
        }
    }

    private func show(_ measured: [RunningAppMemory]) {
        guard holdsAppOrder else {
            apps = measured
            return
        }
        apps = apps.compactMap { shown in measured.first { $0.id == shown.id } }
    }

    func refreshTotals(services: AppServices) {
        freedBytes = services.cleanup?.ledger.totalBytes ?? 0
    }

    func quit(_ app: RunningAppMemory) {
        NSRunningApplication(processIdentifier: app.id)?.terminate()
    }

    func freeMemory(services: AppServices) {
        tuneUp.selected = [.memory]
        tuneUp.run(services: services)
    }

    func cleanJunk(services: AppServices) {
        guard begin(.junk, services: services) else { return }
        let model = SystemJunkModel()
        junk = model
        Task {
            model.scan(services: services)
            await model.waitForScan()
            scanning = nil
            guard !model.tree.removalRequests.isEmpty else {
                junk = nil
                notice = .noJunk
                return
            }
            model.startCleanup(with: services.cleanup)
        }
    }

    func emptyTrash(services: AppServices) {
        guard begin(.trash, services: services) else { return }
        let model = TrashModel()
        trash = model
        Task {
            model.scan()
            await model.waitForScan()
            scanning = nil
            model.startCleanup(with: services.cleanup)
            guard model.session == nil else { return }
            trash = nil
            notice = model.needsFullDiskAccess ? .trashNeedsFullDiskAccess : model.scanFailed ? .trashUnreadable : .emptyTrash
        }
    }

    func closeCleanup(services: AppServices) -> QuickCleanup? {
        guard session?.phase != .running else { return nil }
        let finished: QuickCleanup? = if case .finished = session?.phase { cleanup } else { nil }
        junk = nil
        trash = nil
        refreshTotals(services: services)
        Task { await MemoryRelief.trim() }
        return finished
    }

    private func begin(_ kind: QuickCleanup, services: AppServices) -> Bool {
        guard scanning == nil, session == nil else { return false }
        tuneUp.forget(.memory)
        guard services.cleanup != nil else {
            notice = .unavailable
            return false
        }
        scanning = kind
        notice = nil
        return true
    }

    private static func measured(_ processes: [ProcessMemory]) -> [RunningAppMemory] {
        let own = ProcessInfo.processInfo.processIdentifier
        let running = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != own
        }
        let measured = running.compactMap { app in
            app.bundleURL.map { MeasuredApp(pid: app.processIdentifier, bundlePath: $0.path(percentEncoded: false).trimmingSuffix("/")) }
        }
        return AppMemory.ranking(of: measured, processes: processes, limit: appLimit).compactMap { usage in
            running.first { $0.processIdentifier == usage.pid }.map {
                RunningAppMemory(id: usage.pid, name: $0.localizedName ?? "", icon: $0.icon, bytes: usage.bytes)
            }
        }
    }
}

private extension String {
    func trimmingSuffix(_ suffix: String) -> String {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
    }
}
