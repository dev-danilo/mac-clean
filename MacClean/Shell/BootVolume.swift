import Foundation

nonisolated struct BootVolume: Equatable, Sendable {
    let name: String
    let totalBytes: Int64
    let availableBytes: Int64

    var usedBytes: Int64 {
        max(0, totalBytes - availableBytes)
    }

    @concurrent
    static func read() async -> BootVolume? {
        let keys: Set<URLResourceKey> = [
            .volumeLocalizedNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey
        ]
        guard
            let values = try? URL(filePath: "/").resourceValues(forKeys: keys),
            let total = values.volumeTotalCapacity,
            let available = values.volumeAvailableCapacityForImportantUsage
        else { return nil }
        return BootVolume(name: values.volumeLocalizedName ?? "Macintosh HD", totalBytes: Int64(total), availableBytes: available)
    }
}
