import CleanCore
import Foundation
import Observation
import Scanners
import SystemTools

@Observable
final class StartupModel {
    private(set) var entries: [StartupEntry] = []
    private(set) var busy: Set<URL> = []
    private(set) var loginItems: [LoginItem] = []
    private(set) var showsLoginItems = UserDefaults.standard.bool(forKey: showsLoginItemsKey)
    var pendingRemoval: LoginItem?
    private(set) var backgroundItems: [BackgroundItem]?
    private(set) var isReadingBackgroundItems = false
    private(set) var isScanning = false
    private(set) var hasScanned = false
    var pendingTrash: StartupEntry?
    var showsError = false
    private(set) var errorMessage: String? {
        didSet { showsError = errorMessage != nil }
    }
    private static let showsLoginItemsKey = "showsLoginItems"
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var generation = 0
    private let locations = StartupLocations.standard(supportFolder: AppServices.supportFolder)

    func scanIfNeeded(services: AppServices) {
        guard !hasScanned else { return }
        scan(services: services)
    }

    func scan(services: AppServices) {
        guard scanTask == nil else { return }
        isScanning = true
        let policy = services.policy
        scanTask = Task {
            await reload(policy: policy)
            if showsLoginItems {
                await reloadLoginItems()
            }
            isScanning = false
            hasScanned = true
            ScanLog.record(.loginItems)
            scanTask = nil
        }
    }

    func release() {
        guard busy.isEmpty, scanTask == nil else { return }
        entries = []
        loginItems = []
        backgroundItems = nil
        hasScanned = false
    }

    func set(_ entry: StartupEntry, enabled: Bool, services: AppServices) {
        perform(entry, services: services) { service, target throws(StartupError) in
            let prompt = String(localized: "MacClean needs your password to change a system startup item.")
            if enabled {
                try await service.enable(target, prompt: prompt)
            } else {
                try await service.disable(target, prompt: prompt)
            }
        }
    }

    func moveToTrash(_ entry: StartupEntry, services: AppServices) {
        perform(entry, services: services) { service, target throws(StartupError) in
            try await service.moveToTrash(target, prompt: String(localized: "MacClean needs your password to change a system startup item."))
        }
    }

    func showLoginItems() {
        Task { await reloadLoginItems() }
    }

    func readBackgroundItems() {
        guard !isReadingBackgroundItems else { return }
        isReadingBackgroundItems = true
        Task {
            do throws(AppleScriptError) {
                backgroundItems = try await BackgroundItemsService().items(
                    prompt: String(localized: "MacClean needs your password to read background activity.")
                )
            } catch {
                errorMessage = Self.message(for: error)
            }
            isReadingBackgroundItems = false
        }
    }

    func remove(_ item: LoginItem) {
        Task {
            do throws(AppleScriptError) {
                try await LoginItemsService().remove(item)
            } catch {
                errorMessage = Self.message(for: error)
            }
            await reloadLoginItems()
        }
    }

    private func reloadLoginItems() async {
        do throws(AppleScriptError) {
            loginItems = try await LoginItemsService().items()
            setShowsLoginItems(true)
        } catch {
            loginItems = []
            setShowsLoginItems(false)
            errorMessage = Self.message(for: error)
        }
    }

    private func setShowsLoginItems(_ shows: Bool) {
        showsLoginItems = shows
        UserDefaults.standard.set(shows, forKey: Self.showsLoginItemsKey)
    }

    private static func message(for error: AppleScriptError) -> String? {
        switch error {
        case .cancelled: nil
        case .failed(let message) where message.contains("-1743"):
            String(localized: "Allow MacClean to control System Events in System Settings, under Privacy & Security, Automation.")
        case .failed(let message): message
        }
    }

    func protect(_ entry: StartupEntry, services: AppServices) {
        let original = locations.folder(entry.folder).appending(path: entry.plist.lastPathComponent)
        do {
            try services.protectedItems?.protect(original)
            entries.removeAll { $0.id == entry.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func perform(
        _ entry: StartupEntry,
        services: AppServices,
        action: @escaping @Sendable (StartupService, StartupTarget) async throws(StartupError) -> Void
    ) {
        guard let policy = services.policy, !busy.contains(entry.id) else { return }
        busy.insert(entry.id)
        let service = StartupService(policy: policy, userTrash: AppServices.userTrash, locations: locations)
        let target = StartupTarget(plist: entry.plist, label: entry.label, folder: entry.folder, wasLoaded: entry.wasLoaded)
        Task {
            do throws(StartupError) {
                try await action(service, target)
            } catch {
                errorMessage = Self.message(for: error)
            }
            await reload(policy: policy)
            busy.remove(entry.id)
        }
    }

    private func reload(policy: RemovalPolicy?) async {
        generation += 1
        let current = generation
        let found = await Self.entries(locations: locations, policy: policy)
        if current == generation {
            entries = found
        }
    }

    private static func message(for error: StartupError) -> String? {
        switch error {
        case .cancelled: nil
        case .refused: String(localized: "This item is protected and was not changed.")
        case .occupied: String(localized: "There is already a file with this name. Scan again.")
        case .invalidItem: String(localized: "This item changed since the scan. Scan again.")
        case .failed(let message): message.isEmpty ? String(localized: "macOS did not report a result. Scan again.") : message
        }
    }

    @concurrent
    private nonisolated static func entries(locations: StartupLocations, policy: RemovalPolicy?) async -> [StartupEntry] {
        let installed = AppInventory(folders: AppInventory.standardFolders(home: URL.homeDirectory)).scan()
        return StartupScanner(locations: locations, isVisible: { policy?.screen($0) == nil }).scan(installed: installed)
    }
}
