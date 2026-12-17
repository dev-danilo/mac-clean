import CleanCore
import SwiftUI

struct RootView: View {
    @Bindable var models: ChannelModels

    @AppStorage(PreferenceKey.exampleChannelEnabled) private var exampleEnabled = false
    @State private var isCompactWindow = false

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $models.selection, showsExample: exampleEnabled)
        } detail: {
            switch visibleSelection {
            case .example:
                ExampleChannelView(model: models.example)
            case .channel(.home):
                HomeChannelView(model: models.home) { models.selection = .channel($0) }
            case .channel(.systemJunk):
                SystemJunkChannelView(model: models.systemJunk)
            case .channel(.leftovers):
                LeftoversChannelView(model: models.leftovers)
            case .channel(.trash):
                TrashChannelView(model: models.trash)
            case .channel(.spaceLens):
                SpaceLensChannelView(model: models.spaceLens)
            case .channel(.largeAndOld):
                LargeFilesChannelView(model: models.largeFiles)
            case .channel(.uninstaller):
                UninstallerChannelView(model: models.uninstaller)
            case .channel(.duplicates):
                DuplicatesChannelView(model: models.duplicates)
            case .channel(.disks):
                DisksChannelView(model: models.disks)
            case .channel(.loginItems):
                StartupChannelView(model: models.startup) { models.selection = .channel(.leftovers) }
            case .channel(.tuneUp):
                TuneUpChannelView(tuneUp: models.tuneUp, privacy: models.privacy)
            case .channel(.appUpdater):
                UpdaterChannelView(model: models.updater)
            }
        }
        .frame(minWidth: 640, minHeight: 480)
        .onGeometryChange(for: Bool.self) { $0.size.width < WindowLayout.compactWidth } action: { isCompactWindow = $0 }
        .environment(\.isCompactWindow, isCompactWindow)
        .environment(models.findings)
        .onChange(of: visibleSelection) { old, _ in models.release(old) }
    }

    private var visibleSelection: SidebarDestination {
        models.selection == .example && !exampleEnabled ? .channel(.home) : models.selection
    }
}
