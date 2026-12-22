import CleanCore
import SwiftUI

struct SidebarView: View {
    @Binding var selection: SidebarDestination
    let showsExample: Bool

    @Environment(ChannelFindings.self) private var findings

    var body: some View {
        List(selection: $selection) {
            ForEach(ChannelGroup.allCases) { group in
                Section(group.title) {
                    ForEach(group.channels) { channel in
                        Label(channel.title, systemImage: channel.symbolName)
                            .badge(badge(for: .channel(channel)))
                            .tag(SidebarDestination.channel(channel))
                    }
                }
            }
            if showsExample {
                Section("Developer") {
                    Label("Example", systemImage: "testtube.2")
                        .badge(badge(for: .example))
                        .tag(SidebarDestination.example)
                }
            }
        }
        .listStyle(.sidebar)
        .scrollEdgeEffectStyle(.hard, for: .bottom)
        .safeAreaBar(edge: .bottom) {
            DiskMeterView(refreshID: findings.revision) {
                selection = .channel(.disks)
            }
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 300)
    }

    private func badge(for destination: SidebarDestination) -> Text? {
        let bytes = findings.bytes(for: destination)
        return bytes > 0 ? Text(bytes: bytes) : nil
    }
}
