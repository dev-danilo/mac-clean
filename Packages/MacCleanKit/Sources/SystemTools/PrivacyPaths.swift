import Foundation

public enum PrivacyPaths {
    public static let safariHistory = ["History.db", "History.db-wal", "History.db-shm"].map { "Library/Safari/" + $0 }
    public static let safariCookies = [
        "Library/Containers/com.apple.Safari/Data/Library/Cookies/Cookies.binarycookies"
    ]
    public static let safariCache = [
        "Library/Containers/com.apple.Safari/Data/Library/Caches/com.apple.Safari",
        "Library/Caches/com.apple.Safari"
    ]

    public static let chromiumHistory = ["History", "History-journal", "History Provider Cache", "Visited Links", "Top Sites", "Top Sites-journal"]
    public static let chromiumCookies = ["Network/Cookies", "Network/Cookies-journal", "Cookies", "Cookies-journal"]
    public static let chromiumCache = ["Cache", "Code Cache", "GPUCache"]
    public static let firefoxCookies = ["cookies.sqlite", "cookies.sqlite-wal", "cookies.sqlite-shm"]
    public static let firefoxHistory = "places.sqlite"
    public static let firefoxIcons = ["favicons.sqlite", "favicons.sqlite-wal", "favicons.sqlite-shm"]

    public static func url(_ path: String, in folder: URL) -> URL {
        folder.appending(path: path)
    }
}
