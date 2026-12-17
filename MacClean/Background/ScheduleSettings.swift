import CleanCore
import Foundation

enum ScanFrequencyChoice: String, CaseIterable, Identifiable {
    case weekly
    case monthly

    var id: Self { self }
}

enum ScheduleSettings {
    static let defaultMinimumBytes = 1_000_000_000

    static var defaults: [String: Any] {
        [
            PreferenceKey.scanFrequency: ScanFrequencyChoice.weekly.rawValue,
            PreferenceKey.scanWeekday: 2,
            PreferenceKey.scanMonthDay: 1,
            PreferenceKey.scanPeriod: ScanSchedule.Period.morning.rawValue,
            PreferenceKey.scanMinimumBytes: defaultMinimumBytes
        ]
    }

    static func schedule(from store: UserDefaults = .standard) -> ScanSchedule {
        let frequency = store.string(forKey: PreferenceKey.scanFrequency).flatMap(ScanFrequencyChoice.init) ?? .weekly
        let period = store.string(forKey: PreferenceKey.scanPeriod).flatMap(ScanSchedule.Period.init) ?? .morning
        return switch frequency {
        case .weekly:
            ScanSchedule(frequency: .weekly(weekday: store.integer(forKey: PreferenceKey.scanWeekday)), period: period)
        case .monthly:
            ScanSchedule(frequency: .monthly(day: store.integer(forKey: PreferenceKey.scanMonthDay)), period: period)
        }
    }

    static func restart(at date: Date = .now, in store: UserDefaults = .standard) {
        store.set(date.timeIntervalSinceReferenceDate, forKey: PreferenceKey.scanReference)
    }
}
