public struct MonitorSample: Equatable, Sendable {
    public let cpu: Double?
    public let memory: MemoryUsage

    public init(cpu: Double?, memory: MemoryUsage) {
        self.cpu = cpu
        self.memory = memory
    }
}
