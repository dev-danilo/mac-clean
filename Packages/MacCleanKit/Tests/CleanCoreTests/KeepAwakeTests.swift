import Testing
@testable import CleanCore
import SystemTools

@MainActor
private final class FakeBlocker: SleepBlocking {
    var held: Set<UInt32> = []
    var next: UInt32 = 1
    var refuses = false

    func block() -> UInt32? {
        guard !refuses else { return nil }
        defer { next += 1 }
        held.insert(next)
        return next
    }

    func unblock(_ token: UInt32) {
        held.remove(token)
    }
}

@MainActor
@Suite struct KeepAwakeTests {
    @Test func holdsOneAssertionUntilStopped() {
        let blocker = FakeBlocker()
        let awake = KeepAwake(blocker: blocker)
        awake.start(for: nil)
        awake.start(for: nil)
        #expect(awake.isActive)
        #expect(blocker.held == [2])
        awake.stop()
        #expect(!awake.isActive)
        #expect(blocker.held.isEmpty)
    }

    @Test func releasesWhenTheTimeEnds() async throws {
        let blocker = FakeBlocker()
        let awake = KeepAwake(blocker: blocker)
        awake.start(for: .milliseconds(20))
        #expect(awake.endsAt != nil)
        let deadline = ContinuousClock.now + .seconds(5)
        while awake.isActive && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(!awake.isActive)
        #expect(blocker.held.isEmpty)
    }

    @Test func refusedAssertionStaysInactive() {
        let blocker = FakeBlocker()
        blocker.refuses = true
        let awake = KeepAwake(blocker: blocker)
        awake.start(for: nil)
        #expect(!awake.isActive)
    }

    @Test func milestonesAroundTheTotal() {
        #expect(SpaceMilestone.next(after: 0) == .tenGigabytes)
        #expect(SpaceMilestone.reached(by: 0) == nil)
        #expect(SpaceMilestone.next(after: 10_000_000_000) == .fiftyGigabytes)
        #expect(SpaceMilestone.reached(by: 2_000_000_000_000) == .oneTerabyte)
        #expect(SpaceMilestone.next(after: 2_000_000_000_000) == nil)
    }
}
