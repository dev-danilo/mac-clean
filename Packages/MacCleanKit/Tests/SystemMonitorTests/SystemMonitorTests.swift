import Foundation
import Testing
@testable import SystemMonitor

private final class FakeReader: MonitorReading, @unchecked Sendable {
    private let lock = NSLock()
    private var reads = 0
    private var busy: UInt64 = 0

    var memoryReads: Int {
        lock.withLock { reads }
    }

    func cpuTicks() -> CPUTicks? {
        lock.withLock {
            busy += 50
            return CPUTicks(busy: busy, total: busy * 2)
        }
    }

    func memory() -> MemoryUsage? {
        lock.withLock {
            reads += 1
            return MemoryUsage(usedBytes: 8, totalBytes: 16)
        }
    }

    func network() -> NetworkCounters? { nil }
    func battery() -> BatteryStatus? { nil }
    func gpuUsage() -> Double? { nil }
    func thermal() -> ProcessInfo.ThermalState? { nil }
    func temperatures() -> ComponentTemperatures { ComponentTemperatures() }
    func processes() -> [ProcessMemory] { [] }
}

@Suite struct CPUTicksTests {
    @Test func usageIsTheBusyShareOfTheElapsedTicks() {
        let earlier = CPUTicks(busy: 100, total: 400)
        let later = CPUTicks(busy: 160, total: 500)
        #expect(later.usage(since: earlier) == 0.6)
    }

    @Test func noElapsedTicksGivesNoUsage() {
        let ticks = CPUTicks(busy: 10, total: 100)
        #expect(ticks.usage(since: ticks) == nil)
    }

    @Test func counterResetGivesNoUsage() {
        #expect(CPUTicks(busy: 5, total: 200).usage(since: CPUTicks(busy: 50, total: 100)) == nil)
    }
}

@Suite struct MemoryUsageTests {
    @Test func fractionIsClamped() {
        #expect(MemoryUsage(usedBytes: 20, totalBytes: 10).fraction == 1)
        #expect(MemoryUsage(usedBytes: 5, totalBytes: 0).fraction == 0)
        #expect(MemoryUsage(usedBytes: 5, totalBytes: 10).fraction == 0.5)
    }
}

@Suite struct KernelReaderTests {
    @Test func readsRealValues() {
        let reader = KernelReader()
        let ticks = reader.cpuTicks()
        let memory = reader.memory()
        #expect((ticks?.total ?? 0) > 0)
        #expect((memory?.totalBytes ?? 0) > 0)
        #expect((memory?.usedBytes ?? 0) > 0)
        #expect((memory?.usedBytes ?? .max) <= (memory?.totalBytes ?? 0))
    }
}

@Suite struct SystemMonitorTests {
    @Test func timerRunsOnlyWhileSomeoneObserves() async throws {
        let monitor = SystemMonitor(reader: FakeReader(), interval: .milliseconds(20))
        #expect(await monitor.isRunning == false)

        var stream: AsyncStream<MonitorSample>? = await monitor.samples()
        #expect(await monitor.isRunning)
        #expect(await monitor.observerCount == 1)

        var iterator = stream?.makeAsyncIterator()
        let first = await iterator?.next()
        #expect(first?.cpu == nil)
        let second = await iterator?.next()
        #expect(second?.cpu == 0.5)

        iterator = nil
        stream = nil
        try await waitUntil { await monitor.isRunning == false }
        #expect(await monitor.observerCount == 0)
    }

    @Test func stopsReadingAfterTheLastObserverLeaves() async throws {
        let reader = FakeReader()
        let monitor = SystemMonitor(reader: reader, interval: .milliseconds(10))
        var stream: AsyncStream<MonitorSample>? = await monitor.samples()
        var iterator = stream?.makeAsyncIterator()
        _ = await iterator?.next()
        _ = await iterator?.next()
        iterator = nil
        stream = nil
        try await waitUntil { await monitor.isRunning == false }
        let reads = reader.memoryReads
        try await Task.sleep(for: .milliseconds(100))
        #expect(reader.memoryReads == reads)
    }

    @Test func twoObserversShareOneTimer() async throws {
        let monitor = SystemMonitor(reader: FakeReader(), interval: .milliseconds(20))
        var first: AsyncStream<MonitorSample>? = await monitor.samples()
        var second: AsyncStream<MonitorSample>? = await monitor.samples()
        #expect(await monitor.observerCount == 2)
        first = nil
        try await waitUntil { await monitor.observerCount == 1 }
        #expect(await monitor.isRunning)
        second = nil
        try await waitUntil { await monitor.isRunning == false }
        _ = (first, second)
    }

    private func waitUntil(_ condition: () async -> Bool) async throws {
        for _ in 0..<100 {
            if await condition() { return }
            try await Task.sleep(for: .milliseconds(20))
        }
        Issue.record("Condition was not met in time")
    }
}
