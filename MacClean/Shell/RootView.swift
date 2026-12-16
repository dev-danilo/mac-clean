import CleanCore
import SwiftUI

struct RootView: View {
    @SceneStorage("selectedChannel") private var selection = SidebarDestination.channel(.home)
    @AppStorage(PreferenceKey.exampleChannelEnabled) private var exampleEnabled = false
    @State private var findings = ChannelFindings()
    @State private var example = ExampleChannelModel()
    @State private var systemJunk: SystemJunkModel
    @State private var leftovers: LeftoversModel
    @State private var uninstaller = UninstallerModel()
    @State private var home: HomeModel
    @State private var trash = TrashModel()
    @State private var largeFiles = LargeFilesModel()
    @State private var spaceLens = SpaceLensModel()
    @State private var disks = DisksModel()
    @State private var duplicates = DuplicatesModel()
    @State private var startup = StartupModel()
    @State private var tuneUp = TuneUpModel()
    @State private var privacy = PrivacyModel()
    @State private var updater = UpdaterModel()
    @State private var isCompactWindow = false

    init() {
        let junk = SystemJunkModel()
        let leftovers = LeftoversModel()
        _systemJunk = State(initialValue: junk)
        _leftovers = State(initialValue: leftovers)
        _home = State(initialValue: HomeModel(junk: junk, leftovers: leftovers))
    }

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $selection, showsExample: exampleEnabled)
        } detail: {
            switch visibleSelection {
            case .example:
                ExampleChannelView(model: example)
            case .channel(.home):
                HomeChannelView(model: home) { selection = .channel($0) }
            case .channel(.systemJunk):
                SystemJunkChannelView(model: systemJunk)
            case .channel(.leftovers):
                LeftoversChannelView(model: leftovers)
            case .channel(.trash):
                TrashChannelView(model: trash)
            case .channel(.spaceLens):
                SpaceLensChannelView(model: spaceLens)
            case .channel(.largeAndOld):
                LargeFilesChannelView(model: largeFiles)
            case .channel(.uninstaller):
                UninstallerChannelView(model: uninstaller)
            case .channel(.duplicates):
                DuplicatesChannelView(model: duplicates)
            case .channel(.disks):
                DisksChannelView(model: disks)
            case .channel(.loginItems):
                StartupChannelView(model: startup) { selection = .channel(.leftovers) }
            case .channel(.tuneUp):
                TuneUpChannelView(tuneUp: tuneUp, privacy: privacy)
            case .channel(.appUpdater):
                UpdaterChannelView(model: updater)
            }
        }
        .frame(minWidth: 640, minHeight: 480)
        .onGeometryChange(for: Bool.self) { $0.size.width < WindowLayout.compactWidth } action: { isCompactWindow = $0 }
        .environment(\.isCompactWindow, isCompactWindow)
        .environment(findings)
        .focusedSceneValue(\.sidebarSelection, $selection)
        .onChange(of: visibleSelection) { old, _ in release(old) }
        .onAppear(perform: ActivationPolicy.showInDock)
        .onDisappear {
            spaceLens.scheduleRelease()
            ActivationPolicy.hideFromDock()
        }
    }

    private func release(_ destination: SidebarDestination) {
        switch destination {
        case .channel(.largeAndOld):
            largeFiles.release()
        case .channel(.spaceLens):
            spaceLens.scheduleRelease()
        case .channel(.trash):
            trash.release()
        case .channel(.uninstaller):
            uninstaller.release()
        case .channel(.disks):
            disks.release()
        case .channel(.duplicates):
            duplicates.release()
        case .channel(.loginItems):
            startup.release()
        case .channel(.tuneUp):
            privacy.release()
        case .channel(.appUpdater):
            updater.release()
        default:
            break
        }
    }

    private var visibleSelection: SidebarDestination {
        selection == .example && !exampleEnabled ? .channel(.home) : selection
    }
}
