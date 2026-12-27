import Foundation

public protocol MonitorReading: Sendable {
    func cpuTicks() -> CPUTicks?
    func memory() -> MemoryUsage?
    func network() -> NetworkCounters?
    func battery() -> BatteryStatus?
    func gpuUsage() -> Double?
    func thermal() -> ProcessInfo.ThermalState?
    func temperatures() -> ComponentTemperatures
    func processes() -> [ProcessMemory]
}
