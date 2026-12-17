import Foundation
import IOKit.pwr_mgt
import Observation

@MainActor
public protocol SleepBlocking {
    func block() -> UInt32?
    func unblock(_ token: UInt32)
}

public struct DisplaySleepBlocker: SleepBlocking {
    public init() {}

    public func block() -> UInt32? {
        var identifier = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "MacClean keeps the screen awake" as CFString,
            &identifier
        )
        return result == kIOReturnSuccess ? identifier : nil
    }

    public func unblock(_ token: UInt32) {
        IOPMAssertionRelease(token)
    }
}

@MainActor
@Observable
public final class KeepAwake {
    public private(set) var isActive = false
    public private(set) var endsAt: Date?

    @ObservationIgnored private let blocker: any SleepBlocking
    @ObservationIgnored private var token: UInt32?
    @ObservationIgnored private var expiry: Task<Void, Never>?

    public init(blocker: any SleepBlocking = DisplaySleepBlocker()) {
        self.blocker = blocker
    }

    public func start(for duration: Duration?) {
        stop()
        guard let token = blocker.block() else { return }
        self.token = token
        isActive = true
        guard let duration else { return }
        endsAt = Date.now.addingTimeInterval(duration / .seconds(1))
        expiry = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    public func stop() {
        expiry?.cancel()
        expiry = nil
        endsAt = nil
        isActive = false
        guard let token else { return }
        self.token = nil
        blocker.unblock(token)
    }
}
