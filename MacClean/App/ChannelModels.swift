import CleanCore
import Foundation
import Observation

@Observable
final class ChannelModels {
    var selection = SidebarDestination.stored {
        didSet {
            UserDefaults.standard.set(selection.rawValue, forKey: PreferenceKey.selectedChannel)
        }
    }

    let findings = ChannelFindings()
    let example = ExampleChannelModel()
    let systemJunk: SystemJunkModel
    let leftovers: LeftoversModel
    let home: HomeModel
    let uninstaller = UninstallerModel()
    let trash = TrashModel()
    let largeFiles = LargeFilesModel()
    let spaceLens = SpaceLensModel()
    let disks = DisksModel()
    let duplicates = DuplicatesModel()
    let startup = StartupModel()
    let tuneUp = TuneUpModel()
    let privacy = PrivacyModel()
    let updater = UpdaterModel()

    init() {
        let junk = SystemJunkModel()
        let leftovers = LeftoversModel()
        systemJunk = junk
        self.leftovers = leftovers
        home = HomeModel(junk: junk, leftovers: leftovers)
    }

    var isBusy: Bool {
        let sessions: [CleanupSession?] = [
            example.session, systemJunk.session, leftovers.session, uninstaller.session, trash.session,
            largeFiles.session, spaceLens.session, disks.session, duplicates.session
        ]
        return sessions.contains { $0 != nil }
            || updater.isBusy || tuneUp.isRunning || privacy.isCleaning
            || !startup.busy.isEmpty || !disks.ejecting.isEmpty
    }

    var isScanning: Bool {
        home.isScanning || systemJunk.isScanning || leftovers.isScanning || uninstaller.isScanning
            || trash.isScanning || largeFiles.isScanning || spaceLens.isScanning || duplicates.isScanning
            || startup.isScanning || privacy.isScanning || updater.isChecking || disks.hasScanInProgress
    }

    func rescan(after cleanup: QuickCleanup, services: AppServices) {
        switch cleanup {
        case .junk where systemJunk.hasScanned:
            systemJunk.scan(services: services)
        case .trash where trash.hasScanned:
            trash.scan()
        default:
            break
        }
    }

    func release(_ destination: SidebarDestination) {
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
}
