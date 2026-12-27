import Foundation

public struct MonitorSample: Equatable, Sendable {
    public let cpu: Double?
    public let memory: MemoryUsage
    public let network: NetworkRate?
    public let battery: BatteryStatus?
    public let gpu: Double?
    public let thermal: ProcessInfo.ThermalState?
    public let temperatures: ComponentTemperatures

    public init(
        cpu: Double?, memory: MemoryUsage, network: NetworkRate? = nil,
        battery: BatteryStatus? = nil, gpu: Double? = nil, thermal: ProcessInfo.ThermalState? = nil,
        temperatures: ComponentTemperatures = ComponentTemperatures()
    ) {
        self.cpu = cpu
        self.memory = memory
        self.network = network
        self.battery = battery
        self.gpu = gpu
        self.thermal = thermal
        self.temperatures = temperatures
    }
}
