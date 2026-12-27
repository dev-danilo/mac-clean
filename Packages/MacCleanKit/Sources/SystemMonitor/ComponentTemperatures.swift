import Foundation

public struct SensorReading: Equatable, Sendable {
    public let name: String
    public let celsius: Double

    public init(name: String, celsius: Double) {
        self.name = name
        self.celsius = celsius
    }
}

public enum TemperatureComponent: Sendable {
    case chip
    case storage
    case battery

    public var expectedLimit: Double {
        switch self {
        case .chip: 95
        case .storage: 70
        case .battery: 40
        }
    }

    public func isExpected(_ celsius: Double) -> Bool {
        celsius <= expectedLimit
    }
}

public struct ComponentTemperatures: Equatable, Sendable {
    public let chip: Double?
    public let storage: Double?
    public let battery: Double?

    public init(chip: Double? = nil, storage: Double? = nil, battery: Double? = nil) {
        self.chip = chip
        self.storage = storage
        self.battery = battery
    }

    public init(readings: [SensorReading]) {
        let valid = readings.filter { $0.celsius > 0 && $0.celsius < 150 }
        func hottest(_ matches: (String) -> Bool) -> Double? {
            valid.filter { matches($0.name) }.map(\.celsius).max()
        }
        self.init(
            chip: hottest(Self.isChip),
            storage: hottest(Self.isStorage),
            battery: hottest(Self.isBattery)
        )
    }

    static func reads(_ name: String) -> Bool {
        isChip(name) || isStorage(name) || isBattery(name)
    }

    private static func isChip(_ name: String) -> Bool {
        name.hasPrefix("PMU tdie")
    }

    private static func isStorage(_ name: String) -> Bool {
        name.hasPrefix("NAND")
    }

    private static func isBattery(_ name: String) -> Bool {
        name == "gas gauge battery"
    }
}
