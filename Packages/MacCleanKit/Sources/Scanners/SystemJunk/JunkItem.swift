import Foundation

public struct JunkItem: Sendable {
    public enum Removal: Equatable, Sendable {
        case trash
        case gitWorktree(commonDirectory: URL)
        case unavailableSimulator
    }

    public let url: URL
    public let size: UInt64
    public let isChecked: Bool
    public let detail: JunkDetail?
    public let removal: Removal
    public let holds: [WorktreeHold]

    public var isLocked: Bool {
        !holds.isEmpty
    }
}
