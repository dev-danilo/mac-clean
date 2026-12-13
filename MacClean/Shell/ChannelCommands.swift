import CleanCore
import SwiftUI

struct ChannelCommands: Commands {
    @FocusedBinding(\.channelSelection) private var selection

    var body: some Commands {
        CommandGroup(before: .sidebar) {
            ForEach(Channel.allCases) { channel in
                Button(channel.title, systemImage: channel.symbolName) {
                    selection = channel
                }
                .keyboardShortcut(channel.keyEquivalent, modifiers: channel.keyModifiers)
                .disabled(selection == nil)
            }
            Divider()
        }
    }
}
