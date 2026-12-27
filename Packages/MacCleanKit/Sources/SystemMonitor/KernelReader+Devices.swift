import Darwin
import Foundation
import IOKit
import IOKit.ps

extension KernelReader {
    public func network() -> NetworkCounters? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }
        var interfaces: [String: InterfaceBytes] = [:]
        for entry in sequence(first: first, next: { $0.pointee.ifa_next }) {
            guard
                entry.pointee.ifa_addr?.pointee.sa_family == UInt8(AF_LINK),
                entry.pointee.ifa_flags & UInt32(IFF_LOOPBACK) == 0,
                let data = entry.pointee.ifa_data?.assumingMemoryBound(to: if_data.self)
            else { continue }
            let name = String(cString: entry.pointee.ifa_name)
            guard name.hasPrefix("en") else { continue }
            interfaces[name] = InterfaceBytes(received: data.pointee.ifi_ibytes, sent: data.pointee.ifi_obytes)
        }
        return NetworkCounters(interfaces: interfaces)
    }

    public func battery() -> BatteryStatus? {
        guard
            let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard
                let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                let current = description[kIOPSCurrentCapacityKey] as? Int,
                let maximum = description[kIOPSMaxCapacityKey] as? Int, maximum > 0
            else { continue }
            let isCharging = description[kIOPSIsChargingKey] as? Bool ?? false
            return BatteryStatus(level: min(1, Double(current) / Double(maximum)), isCharging: isCharging)
        }
        return nil
    }

    public func gpuUsage() -> Double? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var highest: Double?
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard
                let property = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0),
                let statistics = property.takeRetainedValue() as? [String: Any],
                let percent = statistics["Device Utilization %"] as? Int
            else { continue }
            highest = max(highest ?? 0, min(1, Double(percent) / 100))
        }
        return highest
    }

    public func thermal() -> ProcessInfo.ThermalState? {
        ProcessInfo.processInfo.thermalState
    }

    public func temperatures() -> ComponentTemperatures {
        ComponentTemperatures(readings: TemperatureSensors.shared.readings())
    }

    public func processes() -> [ProcessMemory] {
        let capacity = Int(proc_listallpids(nil, 0))
        guard capacity > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: capacity + 32)
        let count = Int(proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride)))
        guard count > 0 else { return [] }
        var path = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        return pids.prefix(count).compactMap { pid in
            var usage = rusage_info_v4()
            let status = withUnsafeMutablePointer(to: &usage) { pointer in
                pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
            }
            guard status == 0 else { return nil }
            let length = Int(proc_pidpath(pid, &path, UInt32(path.count)))
            guard length > 0 else { return nil }
            let text = String(decoding: path.prefix(length).map(UInt8.init(bitPattern:)), as: UTF8.self)
            return ProcessMemory(pid: pid, path: text, bytes: usage.ri_phys_footprint)
        }
    }
}
