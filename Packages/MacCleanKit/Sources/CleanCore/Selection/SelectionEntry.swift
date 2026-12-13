import Foundation

public struct SelectionEntry<Payload: Sendable>: Sendable {
    public let key: String
    public let payload: Payload
    public let url: URL?
    public let size: UInt64
    public let isChecked: Bool
    public let isLocked: Bool
    public let children: [SelectionEntry]

    public init(
        key: String,
        payload: Payload,
        url: URL? = nil,
        size: UInt64 = 0,
        isChecked: Bool = false,
        isLocked: Bool = false,
        children: [SelectionEntry] = []
    ) {
        self.key = key
        self.payload = payload
        self.url = url
        self.size = size
        self.isChecked = isChecked
        self.isLocked = isLocked
        self.children = children
    }
}
