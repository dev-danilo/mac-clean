import Foundation
@testable import CleanCore

struct FakeRemover: FileRemoving {
    let trash: URL

    func moveToTrash(_ url: URL) throws {
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: url, to: trash.appending(path: "\(UUID().uuidString)-\(url.lastPathComponent)"))
    }

    func removePermanently(_ url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }
}
