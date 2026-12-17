import CleanCore
import Foundation
import Testing

@Suite("Scan schedule")
struct ScanScheduleTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }()
    private let plugged = PowerState(isOnBattery: false, isLowPowerMode: false)

    private func date(_ month: Int, _ day: Int, _ hour: Int, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    @Test("Weekly runs once in the chosen period of the chosen day")
    func weekly() {
        let schedule = ScanSchedule(frequency: .weekly(weekday: 2), period: .afternoon)
        let enabled = date(12, 10, 9)
        #expect(schedule.decision(now: date(12, 14, 12), reference: enabled, power: plugged, calendar: calendar) == .notDue)
        #expect(schedule.decision(now: date(12, 14, 13), reference: enabled, power: plugged, calendar: calendar) == .run)
        #expect(schedule.decision(now: date(12, 14, 15), reference: date(12, 14, 13), power: plugged, calendar: calendar) == .notDue)
        #expect(schedule.decision(now: date(12, 21, 13), reference: date(12, 14, 13), power: plugged, calendar: calendar) == .run)
    }

    @Test("Monthly runs on the chosen day, limited to 28")
    func monthly() {
        let schedule = ScanSchedule(frequency: .monthly(day: 31), period: .morning)
        #expect(schedule.latestSlot(atOrBefore: date(3, 1, 0), calendar: calendar) == date(2, 28, 8))
        #expect(schedule.decision(now: date(2, 28, 8), reference: date(2, 1, 0), power: plugged, calendar: calendar) == .run)
        #expect(schedule.decision(now: date(3, 27, 23), reference: date(2, 28, 9), power: plugged, calendar: calendar) == .notDue)
    }

    @Test("A Mac that was off catches up with a single run")
    func catchUp() {
        let schedule = ScanSchedule(frequency: .weekly(weekday: 2), period: .morning)
        let back = date(12, 17, 22)
        #expect(schedule.decision(now: back, reference: date(11, 2, 9), power: plugged, calendar: calendar) == .run)
        #expect(schedule.decision(now: back.addingTimeInterval(3600), reference: back, power: plugged, calendar: calendar) == .notDue)
    }

    @Test("Waits on battery and in Low Power Mode, then runs")
    func power() {
        let schedule = ScanSchedule(frequency: .weekly(weekday: 2), period: .evening)
        let now = date(12, 14, 20)
        for state in [PowerState(isOnBattery: true, isLowPowerMode: false), PowerState(isOnBattery: false, isLowPowerMode: true)] {
            #expect(schedule.decision(now: now, reference: date(12, 1, 0), power: state, calendar: calendar) == .waitingForPower)
        }
        #expect(schedule.decision(now: now.addingTimeInterval(86400), reference: date(12, 1, 0), power: plugged, calendar: calendar) == .run)
    }

    @Test("Alerts at most once per calendar day")
    func dailyLimit() {
        #expect(DailyLimit.allows(now: date(12, 14, 9), last: nil, calendar: calendar))
        #expect(!DailyLimit.allows(now: date(12, 14, 23), last: date(12, 14, 0), calendar: calendar))
        #expect(DailyLimit.allows(now: date(12, 15, 0), last: date(12, 14, 23), calendar: calendar))
    }
}
