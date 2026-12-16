import Foundation
import SystemTools

public struct FolderCache: CacheStoring {
    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public func data(named name: String) -> Data? {
        try? Data(contentsOf: folder.appending(path: name))
    }

    public func store(_ data: Data, named name: String) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: folder.appending(path: name), options: .atomic)
    }
}
