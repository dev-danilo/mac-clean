import Foundation

public struct PowerState: Equatable, Sendable {
    public let isOnBattery: Bool
    public let isLowPowerMode: Bool

    public init(isOnBattery: Bool, isLowPowerMode: Bool) {
        self.isOnBattery = isOnBattery
        self.isLowPowerMode = isLowPowerMode
    }
}

public struct ScanSchedule: Equatable, Sendable {
    public enum Frequency: Equatable, Sendable {
        case weekly(weekday: Int)
        case monthly(day: Int)
    }

    public enum Period: String, CaseIterable, Sendable {
        case morning
        case afternoon
        case evening

        var startHour: Int {
            switch self {
            case .morning: 8
            case .afternoon: 13
            case .evening: 19
            }
        }
    }

    public enum Decision: Equatable, Sendable {
        case notDue
        case waitingForPower
        case run
    }

    private static let lookBack: TimeInterval = 40 * 24 * 60 * 60

    public let frequency: Frequency
    public let period: Period

    public init(frequency: Frequency, period: Period) {
        self.frequency = frequency
        self.period = period
    }

    public func latestSlot(atOrBefore date: Date, calendar: Calendar) -> Date? {
        var components = DateComponents(hour: period.startHour, minute: 0, second: 0)
        switch frequency {
        case .weekly(let weekday): components.weekday = min(max(weekday, 1), 7)
        case .monthly(let day): components.day = min(max(day, 1), 28)
        }
        var cursor = date.addingTimeInterval(-Self.lookBack)
        var latest: Date?
        while let next = calendar.nextDate(after: cursor, matching: components, matchingPolicy: .nextTime), next <= date {
            latest = next
            cursor = next
        }
        return latest
    }

    public func decision(now: Date, reference: Date, power: PowerState, calendar: Calendar) -> Decision {
        guard let slot = latestSlot(atOrBefore: now, calendar: calendar), slot > reference else { return .notDue }
        return power.isOnBattery || power.isLowPowerMode ? .waitingForPower : .run
    }
}

public enum DailyLimit {
    public static func allows(now: Date, last: Date?, calendar: Calendar) -> Bool {
        guard let last else { return true }
        return !calendar.isDate(last, inSameDayAs: now)
    }
}
