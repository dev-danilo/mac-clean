import Foundation
import Synchronization

public final class SpaceLedger: Sendable {
    private let fileURL: URL
    private let bytesByChannel: Mutex<[String: UInt64]>

    public init(fileURL: URL) throws {
        self.fileURL = fileURL
        bytesByChannel = Mutex(try JSONFile.load([String: UInt64].self, from: fileURL) ?? [:])
    }

    public var totalBytes: UInt64 {
        bytesByChannel.withLock { $0.values.saturatingSum() }
    }

    public func bytes(for channel: Channel) -> UInt64 {
        bytesByChannel.withLock { $0[Self.key(for: channel)] ?? 0 }
    }

    @discardableResult
    public func record(_ bytes: UInt64, for channel: Channel) throws -> [SpaceMilestone] {
        guard bytes > 0 else { return [] }
        return try bytesByChannel.withLock { current in
            var next = current
            let key = Self.key(for: channel)
            next[key] = (next[key] ?? 0).saturatingAdding(bytes)
            try JSONFile.save(next, to: fileURL)
            let crossed = SpaceMilestone.crossed(from: current.values.saturatingSum(), to: next.values.saturatingSum())
            current = next
            return crossed
        }
    }

    private static func key(for channel: Channel) -> String {
        String(channel.rawValue)
    }
}
