import CleanCore
import Foundation

enum ScanLog {
    static func record(_ channel: Channel, at date: Date = .now) {
        var dates = stored
        dates[String(channel.rawValue)] = date
        UserDefaults.standard.set(dates, forKey: PreferenceKey.lastScans)
    }

    static func date(of channel: Channel) -> Date? {
        stored[String(channel.rawValue)]
    }

    private static var stored: [String: Date] {
        UserDefaults.standard.dictionary(forKey: PreferenceKey.lastScans) as? [String: Date] ?? [:]
    }
}
