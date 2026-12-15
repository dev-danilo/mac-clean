import Foundation

struct LibraryEntry: Sendable {
    let url: URL
    let location: LibraryLocation
    let identifier: String?
    let displayIdentifier: String?
    let nameKey: String
    let bundleIdentifier: String?
    let program: String?
}
