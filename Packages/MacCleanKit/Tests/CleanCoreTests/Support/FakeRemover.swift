import Foundation
@testable import CleanCore

struct FakeRemover: FileRemoving {
    let trash: URL

    func moveToTrash(_ url: URL) throws {
        _ = try self.trash(url)
    }

    func trash(_ url: URL) throws -> URL {
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        let destination = trash.appending(path: "\(UUID().uuidString)-\(url.lastPathComponent)")
        try FileManager.default.moveItem(at: url, to: destination)
        return destination
    }

    func removePermanently(_ url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }
}
