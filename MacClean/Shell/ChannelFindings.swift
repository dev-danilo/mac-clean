import Observation

@Observable
final class ChannelFindings {
    private(set) var bytes: [SidebarDestination: UInt64] = [:]
    private(set) var revision = 0

    func set(_ value: UInt64, for destination: SidebarDestination) {
        guard bytes[destination] != value else { return }
        bytes[destination] = value
        revision += 1
    }

    func bytes(for destination: SidebarDestination) -> UInt64 {
        bytes[destination] ?? 0
    }
}
