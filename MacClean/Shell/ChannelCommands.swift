import CleanCore
import SwiftUI

struct ChannelCommands: Commands {
    let window: MainWindowController

    @AppStorage(PreferenceKey.language) private var language = AppLanguage.system

    var body: some Commands {
        CommandGroup(before: .sidebar) {
            ForEach(Channel.allCases) { channel in
                Button(channel.title.resolved(in: language.locale), systemImage: channel.symbolName) {
                    window.models?.selection = .channel(channel)
                }
                .keyboardShortcut(channel.keyEquivalent, modifiers: channel.keyModifiers)
                .disabled(!window.isOpen)
            }
            Divider()
        }
    }
}
