import Foundation

public struct SystemFileRemover: FileRemoving {
    public init() {}

    public func moveToTrash(_ url: URL) throws {
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }

    public func removePermanently(_ url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }
}
