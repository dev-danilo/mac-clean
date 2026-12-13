import Testing
@testable import CleanCore

struct ChannelTests {
    @Test func channelsAreNumberedFromZeroToEleven() {
        #expect(Channel.allCases.map(\.rawValue) == Array(0...11))
    }

    @Test(arguments: [(Channel.home, "00"), (.trash, "06"), (.loginItems, "09"), (.disks, "11")])
    func numberHasTwoDigits(channel: Channel, expected: String) {
        #expect(channel.number == expected)
    }

    @Test func shortcutsAreUnique() {
        let shortcuts = Channel.allCases.map(\.shortcut)
        #expect(Set(shortcuts).count == shortcuts.count)
    }

    @Test(arguments: Channel.allCases.prefix(10))
    func firstTenChannelsUseCommandWithTheirOwnDigit(channel: Channel) {
        #expect(channel.shortcut == ChannelShortcut(digit: channel.rawValue, requiresOption: false))
    }

    @Test func lastTwoChannelsAddOption() {
        #expect(Channel.tuneUp.shortcut == ChannelShortcut(digit: 0, requiresOption: true))
        #expect(Channel.disks.shortcut == ChannelShortcut(digit: 1, requiresOption: true))
    }

    @Test func everyChannelBelongsToExactlyOneGroup() {
        let grouped = ChannelGroup.allCases.flatMap(\.channels).sorted { $0.rawValue < $1.rawValue }
        #expect(grouped == Channel.allCases)
    }
}
