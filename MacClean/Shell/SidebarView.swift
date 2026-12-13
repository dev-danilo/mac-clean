import CleanCore
import SwiftUI

struct SidebarView: View {
    @Binding var selection: Channel

    var body: some View {
        List(selection: $selection) {
            ForEach(ChannelGroup.allCases) { group in
                Section(group.title) {
                    ForEach(group.channels) { channel in
                        Label(channel.title, systemImage: channel.symbolName)
                            .tag(channel)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 300)
    }
}
