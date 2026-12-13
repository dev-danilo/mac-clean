import CleanCore
import SwiftUI

struct RootView: View {
    @SceneStorage("selectedChannel") private var selection: Channel = .home

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $selection)
        } detail: {
            ChannelPlaceholderView(channel: selection)
        }
        .frame(minWidth: 760, minHeight: 480)
        .focusedSceneValue(\.channelSelection, $selection)
        .onAppear(perform: ActivationPolicy.showInDock)
        .onDisappear(perform: ActivationPolicy.hideFromDock)
    }
}
