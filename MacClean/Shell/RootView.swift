import CleanCore
import SwiftUI

struct RootView: View {
    @SceneStorage("selectedChannel") private var selection = SidebarDestination.channel(.home)
    @AppStorage(PreferenceKey.exampleChannelEnabled) private var exampleEnabled = false
    @State private var findings = ChannelFindings()
    @State private var example = ExampleChannelModel()

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $selection, showsExample: exampleEnabled)
        } detail: {
            switch visibleSelection {
            case .example:
                ExampleChannelView(model: example)
            case .channel(let channel):
                ChannelPlaceholderView(channel: channel)
            }
        }
        .frame(minWidth: 760, minHeight: 480)
        .environment(findings)
        .focusedSceneValue(\.sidebarSelection, $selection)
        .onAppear(perform: ActivationPolicy.showInDock)
        .onDisappear(perform: ActivationPolicy.hideFromDock)
    }

    private var visibleSelection: SidebarDestination {
        selection == .example && !exampleEnabled ? .channel(.home) : selection
    }
}
