import Testing
import CleanCore

@Suite("Hold to confirm")
struct HoldToConfirmTests {
    private let start = ContinuousClock.now

    @Test("Releasing early asks for the hint and confirms nothing")
    func releasingEarly() {
        var hold = HoldToConfirm()
        hold.press(at: start)
        #expect(hold.isHolding)
        #expect(hold.release(at: start + .milliseconds(300)) == .tooShort)
        #expect(!hold.isHolding)
        #expect(!hold.isConfirmed)
    }

    @Test("Holding to the end confirms with the time held")
    func holdingToTheEnd() {
        var hold = HoldToConfirm()
        hold.press(at: start)
        #expect(hold.complete(at: start + .milliseconds(1499)) == nil)
        #expect(hold.complete(at: start + .milliseconds(1500)) == .held(.milliseconds(1500)))
        #expect(hold.isConfirmed)
        #expect(hold.release(at: start + .seconds(2)) == .ignored)
    }

    @Test("Releasing after the full time confirms")
    func releasingLate() {
        var hold = HoldToConfirm()
        hold.press(at: start)
        #expect(hold.release(at: start + .seconds(2)) == .confirmed(.held(.seconds(2))))
    }

    @Test("Key repeats do not restart the hold")
    func keyRepeat() {
        var hold = HoldToConfirm()
        hold.press(at: start)
        hold.press(at: start + .milliseconds(800))
        #expect(hold.complete(at: start + .milliseconds(1500)) == .held(.milliseconds(1500)))
    }

    @Test("Escape cancels without a hint")
    func cancel() {
        var hold = HoldToConfirm()
        hold.press(at: start)
        hold.cancel()
        #expect(hold.release(at: start + .seconds(2)) == .ignored)
        #expect(!hold.isConfirmed)
    }

    @Test("Progress fills over the hold")
    func progress() {
        var hold = HoldToConfirm()
        #expect(hold.progress(at: start) == 0)
        hold.press(at: start)
        #expect(hold.progress(at: start + .milliseconds(750)) == 0.5)
        #expect(hold.progress(at: start + .seconds(5)) == 1)
    }

    @Test("A confirmed hold cannot fire again")
    func singleUse() {
        var hold = HoldToConfirm()
        hold.press(at: start)
        _ = hold.complete(at: start + .seconds(2))
        hold.press(at: start + .seconds(3))
        #expect(!hold.isHolding)
        #expect(hold.complete(at: start + .seconds(6)) == nil)
    }

    @Test("The hold produces a token the permanent deletion accepts")
    func tokenFromHold() async throws {
        let sandbox = try Sandbox()
        let item = try sandbox.makeFile(sandbox.userTrash.appending(path: "old.zip"))
        var hold = HoldToConfirm()
        hold.press(at: start)
        let completed = hold.complete(at: start + .seconds(2))
        let gesture = try #require(completed)
        let service = PermanentDeleteService(
            policy: try sandbox.policy(), userTrash: sandbox.userTrash, userID: 501,
            inspector: FakeInspector(), remover: FakeRemover(trash: sandbox.url("Unused"))
        )
        let report = try await service.delete(
            [RemovalRequest(url: item, allocatedSize: 1)], kind: .trashContents,
            confirmation: DeletionConfirmation(items: [item], gesture: gesture)
        )
        #expect(report.entries.map(\.outcome) == [.removed])
    }
}
