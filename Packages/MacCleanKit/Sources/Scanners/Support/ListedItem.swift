import Foundation

struct ListedItem: Sendable {
    let url: URL
    let name: String
    let isDirectory: Bool
    let isSymbolicLink: Bool
    let modified: Date?

    var nameKey: String {
        name.lowercased()
    }

    var fileExtension: String {
        url.pathExtension.lowercased()
    }
}
