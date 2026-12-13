import Foundation

public protocol FileRemoving: Sendable {
    func moveToTrash(_ url: URL) throws
    func removePermanently(_ url: URL) throws
}
