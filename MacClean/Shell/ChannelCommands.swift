import CleanCore
import SwiftUI

struct ChannelCommands: Commands {
    @FocusedBinding(\.sidebarSelection) private var selection
    @AppStorage(PreferenceKey.language) private var language = AppLanguage.system

    var body: some Commands {
        CommandGroup(before: .sidebar) {
            ForEach(Channel.allCases) { channel in
                Button(channel.title.resolved(in: language.locale), systemImage: channel.symbolName) {
                    selection = .channel(channel)
                }
                .keyboardShortcut(channel.keyEquivalent, modifiers: channel.keyModifiers)
                .disabled(selection == nil)
            }
            Divider()
        }
    }
}
