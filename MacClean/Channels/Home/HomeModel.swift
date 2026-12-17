import CleanCore
import Foundation
import Observation
import SystemMonitor

@Observable
final class HomeModel {
    let junk: SystemJunkModel
    let leftovers: LeftoversModel
    var diskView = DiskView.before
    private(set) var isScanning = false
    private(set) var lastScan: (date: Date, duration: Duration)?
    private(set) var sample: MonitorSample?
    @ObservationIgnored private var scanTask: Task<Void, Never>?

    init(junk: SystemJunkModel, leftovers: LeftoversModel) {
        self.junk = junk
        self.leftovers = leftovers
    }

    var foundBytes: UInt64 {
        junk.foundBytes + leftovers.foundBytes
    }

    var hasScanned: Bool {
        lastScan != nil
    }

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
        scanTask = Task {
            let started = ContinuousClock.now
            junk.scan(services: services)
            leftovers.scan(services: services)
            async let junkDone: Void = junk.waitForScan()
            async let leftoversDone: Void = leftovers.waitForScan()
            _ = await (junkDone, leftoversDone)
            lastScan = (.now, .now - started)
            ScanLog.record(.home)
            isScanning = false
            scanTask = nil
        }
    }

    func observe(_ monitor: SystemMonitor) async {
        for await next in await monitor.samples() {
            sample = next
        }
        sample = nil
    }

    func diskUsage(of volume: BootVolume?) -> DiskUsage? {
        volume.map {
            DiskUsage(
                totalBytes: UInt64(max(0, $0.totalBytes)),
                usedBytes: UInt64(max(0, $0.usedBytes)),
                junkBytes: junk.foundBytes,
                selectedBytes: junk.selection.bytes,
                view: diskView
            )
        }
    }
}
