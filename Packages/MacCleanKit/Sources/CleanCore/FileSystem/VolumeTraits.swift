import Foundation

public struct VolumeTraits: Equatable, Sendable {
    public var root: URL
    public var isBootVolume: Bool
    public var isReadOnly: Bool
    public var isNetwork: Bool
    public var isTimeMachine: Bool

    public init(root: URL, isBootVolume: Bool, isReadOnly: Bool, isNetwork: Bool, isTimeMachine: Bool) {
        self.root = root
        self.isBootVolume = isBootVolume
        self.isReadOnly = isReadOnly
        self.isNetwork = isNetwork
        self.isTimeMachine = isTimeMachine
    }
}
