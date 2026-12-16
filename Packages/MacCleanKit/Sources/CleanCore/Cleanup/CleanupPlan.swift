import Foundation

public struct CleanupPlan: Sendable {
    public enum Destination: Equatable, Sendable {
        case trash
        case permanent(PermanentDeletionKind)
    }

    public let steps: [CleanupStep]
    public let channel: Channel?
    public let exceptions: [LocalizedStringResource]
    let stillApplies: @Sendable (RemovalRequest) -> Bool

    public init(
        steps: [CleanupStep],
        channel: Channel?,
        exceptions: [LocalizedStringResource] = [],
        stillApplies: @escaping @Sendable (RemovalRequest) -> Bool = { _ in true }
    ) {
        self.stillApplies = stillApplies
        self.steps = steps.filter { !$0.requests.isEmpty }
        self.channel = channel
        self.exceptions = exceptions
    }

    public init(
        requests: [RemovalRequest],
        destination: Destination,
        channel: Channel?,
        exceptions: [LocalizedStringResource] = [],
        stillApplies: @escaping @Sendable (RemovalRequest) -> Bool = { _ in true }
    ) {
        let route: CleanupStep.Route = switch destination {
        case .trash: .trash
        case .permanent(let kind): .permanent(kind)
        }
        self.init(steps: [CleanupStep(route: route, requests: requests)], channel: channel, exceptions: exceptions, stillApplies: stillApplies)
    }

    public var requests: [RemovalRequest] {
        steps.flatMap(\.requests)
    }

    public var trashRequests: [RemovalRequest] {
        steps.filter { !$0.route.deletesPermanently }.flatMap(\.requests)
    }

    public var deletedRequests: [RemovalRequest] {
        steps.filter(\.route.deletesPermanently).flatMap(\.requests)
    }

    public var requiresHold: Bool {
        steps.contains(where: \.route.deletesPermanently)
    }

    public var destination: Destination {
        for step in steps {
            if case .permanent(let kind) = step.route {
                return .permanent(kind)
            }
        }
        return .trash
    }

    public var totalBytes: UInt64 {
        requests.lazy.map(\.allocatedSize).saturatingSum()
    }
}
