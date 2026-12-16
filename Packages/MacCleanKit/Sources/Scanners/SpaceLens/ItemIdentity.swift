import Darwin
import Foundation

public struct ItemIdentity: Equatable, Sendable {
    let device: Int32
    let fileID: UInt64
    let volume: String?

    public func isOnSameVolume(as other: ItemIdentity) -> Bool {
        device == other.device && volume == other.volume
    }

    public init?(of url: URL) {
        var info = stat()
        guard lstat(url.path(percentEncoded: false), &info) == 0 else { return nil }
        device = info.st_dev
        fileID = info.st_ino
        volume = try? url.resourceValues(forKeys: [.volumeUUIDStringKey]).volumeUUIDString
    }
}
