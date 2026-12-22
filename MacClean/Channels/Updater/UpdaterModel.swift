import AppKit
import CleanCore
import Foundation
import Observation
import Scanners
import SystemTools

enum UpdateStatus: Equatable {
    case installing
    case installed
    case failed(UpdateError)
}

@Observable
final class UpdaterModel {
    private(set) var updates: [AppUpdate] = []
    private(set) var statuses: [URL: UpdateStatus] = [:]
    private(set) var isChecking = false
    private(set) var hasChecked = false
    private(set) var isUpdatingAll = false
    var showsError = false
    private(set) var errorMessage: String? {
        didSet { showsError = errorMessage != nil }
    }
    private static let quitTimeout = Duration.seconds(10)
    private static let ignoredFile = AppServices.supportFolder.appending(path: "ignored-updates.json")
    private let ignored = IgnoredUpdatesStore(fileURL: ignoredFile)

    var installable: [AppUpdate] {
        updates.filter { $0.package != nil && statuses[$0.id] != .installed && statuses[$0.id] != .installing }
    }

    var isBusy: Bool {
        isUpdatingAll || statuses.values.contains(.installing)
    }

    func checkIfNeeded() {
        guard !hasChecked else { return }
        check()
    }

    func check() {
        guard !isChecking, !isBusy else { return }
        isChecking = true
        Task {
            updates = await Self.available(ignoring: ignored)
            statuses = [:]
            isChecking = false
            hasChecked = true
            ScanLog.record(.appUpdater)
            await MemoryRelief.trim()
        }
    }

    func release() {
        guard !isChecking, !isBusy else { return }
        updates = []
        statuses = [:]
        hasChecked = false
    }

    func update(_ update: AppUpdate, services: AppServices) {
        guard !isUpdatingAll, statuses[update.id] != .installing, let policy = services.policy else { return }
        Task { await install(update, policy: policy) }
    }

    func quitAndUpdate(_ update: AppUpdate, services: AppServices) {
        guard !isUpdatingAll, statuses[update.id] != .installing, let policy = services.policy else { return }
        statuses[update.id] = .installing
        Task {
            let running = Self.running(update.bundleIdentifier, at: update.app)
            running.forEach { $0.terminate() }
            let deadline = ContinuousClock.now + Self.quitTimeout
            while running.contains(where: { !$0.isTerminated }), ContinuousClock.now < deadline {
                try? await Task.sleep(for: .milliseconds(250))
            }
            guard running.allSatisfy(\.isTerminated) else {
                statuses[update.id] = .failed(.appIsOpen)
                return
            }
            await install(update, policy: policy)
            if !running.isEmpty {
                _ = try? await NSWorkspace.shared.openApplication(at: update.app, configuration: NSWorkspace.OpenConfiguration())
            }
        }
    }

    func updateAll(services: AppServices) {
        guard !isBusy, let policy = services.policy else { return }
        isUpdatingAll = true
        let pending = installable
        Task {
            for update in pending where updates.contains(where: { $0.id == update.id }) {
                await install(update, policy: policy)
            }
            isUpdatingAll = false
        }
    }

    func ignore(_ update: AppUpdate) {
        do {
            try ignored.ignore(update.newVersion, of: update.bundleIdentifier)
            updates.removeAll { $0.id == update.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func install(_ update: AppUpdate, policy: RemovalPolicy) async {
        guard let package = update.package else { return }
        statuses[update.id] = .installing
        let identifier = update.bundleIdentifier
        let app = update.app
        do throws(UpdateError) {
            try await UpdateInstaller(policy: policy).install(package, over: update.app) {
                await !Self.running(identifier, at: app).isEmpty
            }
            statuses[update.id] = .installed
            SoundEffect.completion.play()
        } catch {
            statuses[update.id] = .failed(error)
        }
    }

    private static func running(_ bundleIdentifier: String, at app: URL) -> [NSRunningApplication] {
        let folder = app.standardizedFileURL.path(percentEncoded: false)
        let prefix = folder.hasSuffix("/") ? folder : folder + "/"
        return NSWorkspace.shared.runningApplications.filter { running in
            running.bundleIdentifier == bundleIdentifier
                || running.bundleURL?.standardizedFileURL.path(percentEncoded: false).hasPrefix(prefix) == true
        }
    }

    static func availableCount() async -> Int {
        await available(ignoring: IgnoredUpdatesStore(fileURL: ignoredFile)).count
    }

    private static func available(ignoring ignored: IgnoredUpdatesStore) async -> [AppUpdate] {
        await found().filter { !ignored.isIgnored($0.newVersion, of: $0.bundleIdentifier) }
    }

    @concurrent
    private nonisolated static func found() async -> [AppUpdate] {
        let others = await SpotlightApps.onOtherVolumes()
        let apps = AppInventory(folders: AppInventory.standardFolders(home: URL.homeDirectory), extraApps: others).scan()
        let checker = UpdateChecker(
            cache: FolderCache(folder: URL.cachesDirectory.appending(path: AppServices.bundleIdentifier, directoryHint: .isDirectory)),
            ownIdentifier: AppServices.bundleIdentifier
        )
        return await checker.updates(for: apps)
    }
}
