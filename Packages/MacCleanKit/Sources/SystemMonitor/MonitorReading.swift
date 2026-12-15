public protocol MonitorReading: Sendable {
    func cpuTicks() -> CPUTicks?
    func memory() -> MemoryUsage?
}
