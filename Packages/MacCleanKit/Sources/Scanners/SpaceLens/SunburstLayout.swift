import FileWalker
import Foundation

public struct SunburstLayout: Sendable {
    public struct Arc: Equatable, Sendable {
        public let ring: Int
        public let start: Double
        public let end: Double
        public let trail: [String]
        public let size: UInt64
        public let branch: Int
        public let isDirectory: Bool
        public let isOther: Bool

        public var name: String? {
            isOther ? nil : trail.last
        }
    }

    public static let holeShare = 0.3

    public let rings: [[Arc]]

    public init(map: SpaceMap, ringCount: Int = 4, smallestSweep: Double = 1.0 / 360) {
        var rings = [[Arc]](repeating: [], count: ringCount)
        let total = Double(map.focus.size)
        if total > 0 {
            Self.place(map.focus, ring: 0, start: 0, trail: map.trail, branch: nil, total: total, smallest: smallestSweep, into: &rings)
        }
        self.rings = rings
    }

    public func arc(x: Double, y: Double, radius: Double) -> Arc? {
        let share = (x * x + y * y).squareRoot() / radius
        guard share >= Self.holeShare, share < 1 else { return nil }
        let ring = Int((share - Self.holeShare) / (1 - Self.holeShare) * Double(rings.count))
        guard rings.indices.contains(ring) else { return nil }
        var turn = atan2(x, -y) / (2 * .pi)
        if turn < 0 {
            turn += 1
        }
        let arcs = rings[ring]
        var low = 0
        var high = arcs.count
        while low < high {
            let middle = (low + high) / 2
            if arcs[middle].end <= turn {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low < arcs.count && arcs[low].start <= turn ? arcs[low] : nil
    }

    private static func place(
        _ parent: SpaceMap.Entry,
        ring: Int,
        start: Double,
        trail: [String],
        branch: Int?,
        total: Double,
        smallest: Double,
        into rings: inout [[Arc]]
    ) {
        guard ring < rings.count else { return }
        var cursor = start
        var other = parent.omittedSize
        var last = branch ?? 0
        for (index, child) in parent.children.enumerated() {
            let sweep = Double(child.size) / total
            guard sweep >= smallest else {
                other &+= child.size
                continue
            }
            let childTrail = trail + [child.name]
            last = branch ?? index
            rings[ring].append(Arc(
                ring: ring, start: cursor, end: cursor + sweep, trail: childTrail, size: child.size,
                branch: last, isDirectory: child.isDirectory && !child.isPackage, isOther: false
            ))
            place(child, ring: ring + 1, start: cursor, trail: childTrail, branch: last, total: total, smallest: smallest, into: &rings)
            cursor += sweep
        }
        let sweep = Double(other) / total
        if sweep >= smallest {
            rings[ring].append(Arc(
                ring: ring, start: cursor, end: cursor + sweep, trail: trail, size: other,
                branch: last, isDirectory: false, isOther: true
            ))
        }
    }
}
