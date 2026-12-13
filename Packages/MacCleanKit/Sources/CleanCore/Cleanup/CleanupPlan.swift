import Foundation

public struct CleanupPlan: Sendable {
    public enum Destination: Equatable, Sendable {
        case trash
        case permanent(PermanentDeletionKind)
    }

    public let requests: [RemovalRequest]
    public let destination: Destination
    public let channel: Channel?
    public let exceptions: [LocalizedStringResource]

    public init(
        requests: [RemovalRequest],
        destination: Destination,
        channel: Channel?,
        exceptions: [LocalizedStringResource] = []
    ) {
        self.requests = requests
        self.destination = destination
        self.channel = channel
        self.exceptions = exceptions
    }

    public var totalBytes: UInt64 {
        requests.reduce(0) { total, request in
            let (sum, overflow) = total.addingReportingOverflow(request.allocatedSize)
            return overflow ? .max : sum
        }
    }
}
