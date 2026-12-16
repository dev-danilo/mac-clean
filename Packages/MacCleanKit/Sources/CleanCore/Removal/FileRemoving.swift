import Foundation

protocol FileRemoving: Sendable {
    func moveToTrash(_ url: URL) throws
    func trash(_ url: URL) throws -> URL
    func removePermanently(_ url: URL) throws
}
