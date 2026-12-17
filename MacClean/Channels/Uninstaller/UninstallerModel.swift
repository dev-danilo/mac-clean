import AppKit
import CleanCore
import Foundation
import Observation
import Scanners

@Observable
final class UninstallerModel {
    private static let quitTimeout = Duration.seconds(10)

    private(set) var footprints: [AppFootprint] = []
    var selectedApp: URL? {
        didSet {
            guard selectedApp != oldValue else { return }
            rebuildTree()
        }
    }
    var searchText = ""
    var tree = SelectionTree<LeftoverRow>([]) {
        didSet { selection = tree.selection }
    }
    var rowSelection: Set<String> = []
    var session: CleanupSession?
    var quitRequest: InstalledApp?
    private(set) var selection = SelectionSummary.empty
    private(set) var isScanning = false
    private(set) var hasScanned = false
    var showsError = false
    private(set) var errorMessage: String? {
        didSet { showsError = errorMessage != nil }
    }
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var cleanedApp: InstalledApp?

    var visibleFootprints: [AppFootprint] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return footprints }
        return footprints.filter { $0.app.name.localizedStandardContains(query) }
    }

    var selectedFootprint: AppFootprint? {
        footprints.first { $0.app.url == selectedApp }
    }

    func scanIfNeeded(services: AppServices) {
        guard !hasScanned, scanTask == nil else { return }
        scan(services: services)
    }

    func release() {
        guard session == nil, quitRequest == nil, !isScanning else { return }
        footprints = []
        selectedApp = nil
        tree = SelectionTree([])
        rowSelection = []
        searchText = ""
        hasScanned = false
        Task { await MemoryRelief.trim() }
    }

    func scan(services: AppServices) {
        guard scanTask == nil else { return }
        isScanning = true
        let policy = services.policy
        scanTask = Task {
            let others = await SpotlightApps.onOtherVolumes()
            footprints = await Self.footprints(otherApps: others, policy: policy)
            if let selectedApp, !footprints.contains(where: { $0.app.url == selectedApp }) {
                self.selectedApp = nil
            } else {
                rebuildTree()
            }
            isScanning = false
            hasScanned = true
            ScanLog.record(.uninstaller)
            scanTask = nil
            await MemoryRelief.trim()
        }
    }

    func protect(_ keys: Set<String>, in store: ProtectedItemsStore?) {
        guard let store else { return }
        if let failure = tree.protect(keys, in: store) {
            errorMessage = failure
        }
        rowSelection.subtract(keys)
        footprints = footprints.compactMap { footprint in
            guard !store.isProtected(footprint.app.url) else { return nil }
            return AppFootprint(
                app: footprint.app,
                appSize: footprint.appSize,
                leftovers: footprint.leftovers.filter { !store.isProtected($0.url) }
            )
        }
        if selectedApp != nil, selectedFootprint == nil {
            selectedApp = nil
        }
    }

    func uninstall(with services: CleanupServices?) {
        guard let app = selectedFootprint?.app, !app.isSecuritySoftware else { return }
        if removesApp, !Self.running(app).isEmpty {
            quitRequest = app
            return
        }
        startCleanup(with: services)
    }

    private var removesApp: Bool {
        tree.removalRequests.contains { request in
            tree.id(forKey: request.url.path(percentEncoded: false)).map { tree.payload(of: $0) }.map {
                if case .installedApp = $0 { true } else { false }
            } ?? false
        }
    }

    func quitAndUninstall(_ app: InstalledApp, with services: CleanupServices?) async {
        quitRequest = nil
        let running = Self.running(app)
        running.forEach { $0.terminate() }
        let deadline = ContinuousClock.now + Self.quitTimeout
        while running.contains(where: { !$0.isTerminated }), ContinuousClock.now < deadline {
            do {
                try await Task.sleep(for: .milliseconds(250))
            } catch {
                return
            }
        }
        guard running.allSatisfy(\.isTerminated) else {
            errorMessage = String(localized: "“\(app.name)” didn't quit, so nothing was removed.")
            return
        }
        guard selectedFootprint?.app == app else { return }
        startCleanup(with: services)
    }

    private func startCleanup(with services: CleanupServices?) {
        guard let services, let app = selectedFootprint?.app else { return }
        var appRequests: [RemovalRequest] = []
        var userItems: [RemovalRequest] = []
        var systemItems: [RemovalRequest] = []
        var hasSharedItems = false
        for request in tree.removalRequests {
            guard let id = tree.id(forKey: request.url.path(percentEncoded: false)) else { continue }
            switch tree.payload(of: id) {
            case .installedApp:
                appRequests.append(request)
            case .leftover(let leftover) where leftover.location.needsAdministrator:
                systemItems.append(request)
            case .leftover(let leftover):
                if leftover.isShared { hasSharedItems = true }
                userItems.append(request)
            case .orphanGroup, .location:
                continue
            }
        }
        var exceptions: [LocalizedStringResource] = []
        if !appRequests.isEmpty && app.needsFinder {
            exceptions.append("The Finder may ask for your password to remove this app.")
        }
        if !systemItems.isEmpty {
            exceptions.append("Items in /Library ask for your administrator password once.")
        }
        if hasSharedItems {
            exceptions.append("Some items are shared with other apps of the same developer.")
        }
        if !appRequests.isEmpty {
            exceptions.append("The app's icon also leaves the Dock. A copy of the Dock settings is saved first.")
        }
        let fileName = String(app.url.deletingPathExtension().lastPathComponent.prefix(40))
        let plan = CleanupPlan(
            steps: UninstallSteps.make(
                app: appRequests.first,
                appNeedsFinder: app.needsFinder,
                userItems: userItems,
                systemItems: systemItems,
                administratorPrompt: String(localized: "MacClean wants to move items of “\(fileName)” to the Trash.")
            ),
            channel: .uninstaller,
            exceptions: exceptions
        )
        cleanedApp = appRequests.isEmpty ? nil : app
        session = CleanupSession(plan: plan, services: services)
    }

    func finishCleanup(_ finished: CleanupSession) {
        guard case .finished(let result) = finished.phase else { return }
        let removed = result.report.entries.filter { $0.outcome == .removed }.map(\.request.url)
        if let app = cleanedApp, removed.contains(app.url) {
            let dock = DockTiles(backupFolder: AppServices.supportFolder.appending(path: "Dock Backups", directoryHint: .isDirectory))
            Task {
                do {
                    try await dock.removeTiles(of: app.url)
                } catch {
                    errorMessage = String(localized: "The app's icon stayed in the Dock: \(error.localizedDescription)")
                }
            }
            footprints.removeAll { $0.app.url == app.url }
            selectedApp = nil
        } else {
            tree = tree.removingItems(at: removed)
        }
        cleanedApp = nil
        rowSelection = []
    }

    private func rebuildTree() {
        rowSelection = []
        guard let footprint = selectedFootprint else {
            tree = SelectionTree([])
            return
        }
        let app = SelectionEntry<LeftoverRow>(
            key: footprint.app.url.path(percentEncoded: false),
            payload: .installedApp(footprint.app),
            url: footprint.app.url,
            size: footprint.appSize,
            isChecked: !footprint.app.isSecuritySoftware,
            isLocked: footprint.app.isSecuritySoftware
        )
        let groups = Dictionary(grouping: footprint.leftovers, by: \.location)
            .sorted { $0.key < $1.key }
            .map { location, leftovers in
                SelectionEntry<LeftoverRow>(
                    key: "location:\(location.rawValue)",
                    payload: .location(location),
                    children: leftovers.map { leftover in
                        SelectionEntry(
                            key: leftover.url.path(percentEncoded: false),
                            payload: .leftover(leftover),
                            url: leftover.url,
                            size: leftover.size,
                            isChecked: leftover.isCheckedByDefault && !footprint.app.isSecuritySoftware,
                            isLocked: footprint.app.isSecuritySoftware
                        )
                    }
                )
            }
        tree = SelectionTree([app] + groups)
    }

    private static func running(_ app: InstalledApp) -> [NSRunningApplication] {
        let path = app.url.standardizedFileURL.path(percentEncoded: false)
        let prefix = path.hasSuffix("/") ? path : path + "/"
        return NSWorkspace.shared.runningApplications.filter { running in
            guard let candidate = running.bundleURL?.standardizedFileURL.path(percentEncoded: false) else { return false }
            return candidate == path || candidate.hasPrefix(prefix)
        }
    }

    @concurrent
    private nonisolated static func footprints(otherApps: [URL], policy: RemovalPolicy?) async -> [AppFootprint] {
        let home = URL.homeDirectory
        let apps = AppInventory(folders: AppInventory.standardFolders(home: home), extraApps: otherApps).scanWithSignatures()
        let scanner = LeftoverScanner(home: home, ownIdentifier: AppServices.bundleIdentifier, isVisible: { policy?.screen($0) == nil })
        return await scanner.footprints(of: apps).sorted { $0.totalSize > $1.totalSize }
    }
}
