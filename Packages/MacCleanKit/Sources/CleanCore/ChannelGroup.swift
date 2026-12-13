public enum ChannelGroup: CaseIterable, Identifiable, Sendable {
    case overview
    case cleanup
    case applications
    case system

    public var id: Self { self }

    public var channels: [Channel] {
        Channel.allCases.filter { $0.group == self }
    }
}
