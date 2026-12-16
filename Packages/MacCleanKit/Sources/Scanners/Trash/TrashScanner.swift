import FileWalker
import Foundation

public enum TrashListing: Sendable {
    case items([TrashItem])
    case needsFullDiskAccess
    case unreadable
}

public struct TrashScanner: Sendable {
    public let trash: URL

    public init(trash: URL) {
        self.trash = trash
    }

    public func scan() async -> TrashListing {
        let keys: [URLResourceKey] = [.addedToDirectoryDateKey, .contentModificationDateKey]
        let urls: [URL]
        do {
            urls = try FileManager.default.contentsOfDirectory(at: trash, includingPropertiesForKeys: keys)
        } catch let error as CocoaError where error.code == .fileReadNoPermission {
            return .needsFullDiskAccess
        } catch let error as NSError where error.domain == NSPOSIXErrorDomain && (error.code == Int(EPERM) || error.code == Int(EACCES)) {
            return .needsFullDiskAccess
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return .items([])
        } catch {
            return .unreadable
        }
        let walker = FileWalker()
        var items: [TrashItem] = []
        for url in urls where !Task.isCancelled && url.lastPathComponent != ".DS_Store" {
            let size = (try? await walker.measure(url).allocatedBytes) ?? 0
            let values = try? url.resourceValues(forKeys: Set(keys))
            items.append(TrashItem(url: url, size: size, trashedAt: values?.addedToDirectoryDate ?? values?.contentModificationDate))
        }
        return .items(items.sorted { ($0.size, $1.name) > ($1.size, $0.name) })
    }
}
