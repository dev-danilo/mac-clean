import CleanCore
import SwiftUI

struct ChannelPlaceholderView: View {
    let channel: Channel

    var body: some View {
        ContentUnavailableView {
            Label(channel.title, systemImage: channel.symbolName)
        } description: {
            Text("This channel will be built in a later stage.")
        }
        .navigationTitle(channel.title)
    }
}
