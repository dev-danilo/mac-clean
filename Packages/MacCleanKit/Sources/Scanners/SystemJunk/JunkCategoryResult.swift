public struct JunkCategoryResult: Sendable {
    public let category: JunkCategory
    public let items: [JunkItem]
    public let notice: JunkNotice?

    public var totalSize: UInt64 {
        items.reduce(0) { $0 &+ $1.size }
    }
}
