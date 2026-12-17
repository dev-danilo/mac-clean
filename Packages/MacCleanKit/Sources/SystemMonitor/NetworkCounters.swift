public struct InterfaceBytes: Equatable, Sendable {
    public let received: UInt32
    public let sent: UInt32

    public init(received: UInt32, sent: UInt32) {
        self.received = received
        self.sent = sent
    }
}

public struct NetworkRate: Equatable, Sendable {
    public let receivedPerSecond: Double
    public let sentPerSecond: Double

    public init(receivedPerSecond: Double, sentPerSecond: Double) {
        self.receivedPerSecond = receivedPerSecond
        self.sentPerSecond = sentPerSecond
    }
}

public struct NetworkCounters: Equatable, Sendable {
    public let interfaces: [String: InterfaceBytes]

    public init(interfaces: [String: InterfaceBytes]) {
        self.interfaces = interfaces
    }

    public func rate(since earlier: NetworkCounters, over elapsed: Duration) -> NetworkRate? {
        let seconds = elapsed / .seconds(1)
        guard seconds > 0 else { return nil }
        var received: UInt64 = 0
        var sent: UInt64 = 0
        for (name, now) in interfaces {
            guard let before = earlier.interfaces[name] else { continue }
            received += Self.delta(from: before.received, to: now.received)
            sent += Self.delta(from: before.sent, to: now.sent)
        }
        return NetworkRate(receivedPerSecond: Double(received) / seconds, sentPerSecond: Double(sent) / seconds)
    }

    private static func delta(from before: UInt32, to now: UInt32) -> UInt64 {
        let delta = now &- before
        return delta > .max / 2 ? 0 : UInt64(delta)
    }
}
