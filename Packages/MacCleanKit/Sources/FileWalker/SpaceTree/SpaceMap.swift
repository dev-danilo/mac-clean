public struct SpaceMap: Equatable, Sendable {
    public struct Limits: Sendable {
        public let depth: Int
        public let listed: Int
        public let nested: Int
        public let smallestShare: Double

        public init(depth: Int = 4, listed: Int = 200, nested: Int = 60, smallestShare: Double = 1.0 / 360) {
            self.depth = depth
            self.listed = listed
            self.nested = nested
            self.smallestShare = smallestShare
        }
    }

    public struct Entry: Equatable, Identifiable, Sendable {
        public let name: String
        public let size: UInt64
        public let isDirectory: Bool
        public let isPackage: Bool
        public let isInaccessible: Bool
        public let children: [Entry]
        public let omittedCount: Int
        public let omittedSize: UInt64

        public init(
            name: String,
            size: UInt64,
            isDirectory: Bool = false,
            isPackage: Bool = false,
            isInaccessible: Bool = false,
            children: [Entry] = [],
            omittedCount: Int = 0,
            omittedSize: UInt64 = 0
        ) {
            self.name = name
            self.size = size
            self.isDirectory = isDirectory
            self.isPackage = isPackage
            self.isInaccessible = isInaccessible
            self.children = children
            self.omittedCount = omittedCount
            self.omittedSize = omittedSize
        }

        public var id: String { name }
    }

    public let trail: [String]
    public let focus: Entry
    public let items: Int
    public let totalBytes: UInt64

    public init(trail: [String], focus: Entry, items: Int, totalBytes: UInt64) {
        self.trail = trail
        self.focus = focus
        self.items = items
        self.totalBytes = totalBytes
    }
}
