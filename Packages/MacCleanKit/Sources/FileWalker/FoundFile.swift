import Foundation

public struct FoundFile: Sendable {
    public let url: URL
    public let attributes: EntryAttributes
    public let isPackage: Bool
}
