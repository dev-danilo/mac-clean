import Foundation

struct VolumeTraits: Equatable, Sendable {
    let root: URL
    let isBootVolume: Bool
    let isReadOnly: Bool
    let isNetwork: Bool
    let isTimeMachine: Bool
    let isBrowsable: Bool
    let identity: String?

    init(root: URL, isBootVolume: Bool, isReadOnly: Bool, isNetwork: Bool, isTimeMachine: Bool, isBrowsable: Bool = true, identity: String? = nil) {
        self.identity = identity
        self.root = root
        self.isBootVolume = isBootVolume
        self.isReadOnly = isReadOnly
        self.isNetwork = isNetwork
        self.isTimeMachine = isTimeMachine
        self.isBrowsable = isBrowsable
    }
}
