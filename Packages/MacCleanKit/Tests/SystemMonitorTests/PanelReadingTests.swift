import Foundation
import Testing
@testable import SystemMonitor

@Suite struct NetworkCountersTests {
    @Test func rateSumsInterfacesAndSurvivesCounterWrap() {
        let earlier = NetworkCounters(interfaces: [
            "en0": InterfaceBytes(received: .max - 99, sent: 0),
            "en1": InterfaceBytes(received: 10, sent: 10)
        ])
        let later = NetworkCounters(interfaces: [
            "en0": InterfaceBytes(received: 100, sent: 400),
            "en1": InterfaceBytes(received: 210, sent: 10),
            "en2": InterfaceBytes(received: 9999, sent: 9999)
        ])
        #expect(later.rate(since: earlier, over: .seconds(2)) == NetworkRate(receivedPerSecond: 200, sentPerSecond: 200))
    }

    @Test func counterResetIsNotReadAsASpike() {
        let earlier = NetworkCounters(interfaces: ["en0": InterfaceBytes(received: 5000, sent: 5000)])
        let later = NetworkCounters(interfaces: ["en0": InterfaceBytes(received: 10, sent: 10)])
        #expect(later.rate(since: earlier, over: .seconds(1)) == NetworkRate(receivedPerSecond: 0, sentPerSecond: 0))
    }

    @Test func noElapsedTimeGivesNoRate() {
        let counters = NetworkCounters(interfaces: [:])
        #expect(counters.rate(since: counters, over: .zero) == nil)
    }
}

@Suite struct AppMemoryTests {
    @Test func helpersCountForTheAppThatContainsThem() {
        let apps = [
            MeasuredApp(pid: 1, bundlePath: "/Applications/Big.app"),
            MeasuredApp(pid: 2, bundlePath: "/Applications/Small.app")
        ]
        let processes = [
            ProcessMemory(pid: 1, path: "/Applications/Big.app/Contents/MacOS/Big", bytes: 10),
            ProcessMemory(pid: 9, path: "/Applications/Big.app/Contents/Helpers/h", bytes: 30),
            ProcessMemory(pid: 2, path: "/Applications/Small.app/Contents/MacOS/Small", bytes: 25),
            ProcessMemory(pid: 7, path: "/Applications/Bigger.app/Contents/MacOS/x", bytes: 500)
        ]
        #expect(AppMemory.ranking(of: apps, processes: processes, limit: 6) == [AppMemory(pid: 1, bytes: 40), AppMemory(pid: 2, bytes: 25)])
        #expect(AppMemory.ranking(of: apps, processes: processes, limit: 1) == [AppMemory(pid: 1, bytes: 40)])
    }

    @Test func nestedAppKeepsItsOwnMemory() {
        let apps = [
            MeasuredApp(pid: 1, bundlePath: "/A.app"),
            MeasuredApp(pid: 2, bundlePath: "/A.app/Contents/B.app")
        ]
        let processes = [ProcessMemory(pid: 5, path: "/A.app/Contents/B.app/Contents/MacOS/h", bytes: 8)]
        #expect(AppMemory.ranking(of: apps, processes: processes, limit: 6) == [AppMemory(pid: 2, bytes: 8)])
    }
}

@Suite struct DeviceReadingTests {
    @Test func realReadingsAreInRange() {
        let reader = KernelReader()
        #expect(reader.network() != nil)
        #expect(reader.processes().contains { $0.pid == ProcessInfo.processInfo.processIdentifier && $0.bytes > 0 })
        if let gpu = reader.gpuUsage() {
            #expect((0...1).contains(gpu))
        }
        if let battery = reader.battery() {
            #expect((0...1).contains(battery.level))
        }
    }
}
