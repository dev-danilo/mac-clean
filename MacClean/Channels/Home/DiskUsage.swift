import Foundation

nonisolated struct DiskUsage: Equatable, Sendable {
    let totalBytes: UInt64
    let usedBytes: UInt64
    let junkBytes: UInt64
    let selectedBytes: UInt64
    let view: DiskView

    var junk: UInt64 {
        min(junkBytes, usedBytes)
    }

    var freed: UInt64 {
        min(selectedBytes, junk)
    }

    var otherBytes: UInt64 {
        usedBytes - junk
    }

    var displayedJunk: UInt64 {
        view == .before ? junk : junk - freed
    }

    var freeBytes: UInt64 {
        let free = totalBytes &- usedBytes
        return view == .before ? free : free + freed
    }
}
