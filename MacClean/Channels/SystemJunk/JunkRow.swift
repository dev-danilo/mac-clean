import Scanners

nonisolated enum JunkRow: Sendable {
    case category(JunkCategory)
    case item(JunkItem)
}
