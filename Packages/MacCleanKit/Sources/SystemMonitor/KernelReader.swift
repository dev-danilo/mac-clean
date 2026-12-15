import Darwin
import Foundation

public struct KernelReader: MonitorReading {
    public init() {}

    public func cpuTicks() -> CPUTicks? {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let result = host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount)
        guard result == KERN_SUCCESS, let info else { return nil }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)), vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride))
        }
        let stride = Int(CPU_STATE_MAX)
        var busy: UInt64 = 0
        var total: UInt64 = 0
        for cpu in 0..<Int(cpuCount) {
            let user = UInt64(UInt32(bitPattern: info[cpu * stride + Int(CPU_STATE_USER)]))
            let system = UInt64(UInt32(bitPattern: info[cpu * stride + Int(CPU_STATE_SYSTEM)]))
            let nice = UInt64(UInt32(bitPattern: info[cpu * stride + Int(CPU_STATE_NICE)]))
            let idle = UInt64(UInt32(bitPattern: info[cpu * stride + Int(CPU_STATE_IDLE)]))
            busy &+= user &+ system &+ nice
            total &+= user &+ system &+ nice &+ idle
        }
        return CPUTicks(busy: busy, total: total)
    }

    public func memory() -> MemoryUsage? {
        var statistics = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { raw in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, raw, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let pageSize = UInt64(sysconf(_SC_PAGESIZE))
        let appPages = UInt64(statistics.internal_page_count) &- UInt64(statistics.purgeable_count)
        let pages = appPages &+ UInt64(statistics.wire_count) &+ UInt64(statistics.compressor_page_count)
        return MemoryUsage(usedBytes: pages &* pageSize, totalBytes: ProcessInfo.processInfo.physicalMemory)
    }
}
