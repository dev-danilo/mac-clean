import Foundation

public protocol CacheStoring: Sendable {
    func data(named name: String) -> Data?
    func store(_ data: Data, named name: String)
}
