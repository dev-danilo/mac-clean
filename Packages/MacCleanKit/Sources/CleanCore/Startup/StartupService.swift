import Foundation
import SystemTools

public struct StartupService: Sendable {
    private let policy: RemovalPolicy
    private let locations: StartupLocations
    private let launch: LaunchControl
    private let administrator: PrivilegedRunner
    private let trash: TrashService

    public init(policy: RemovalPolicy, userTrash: URL, locations: StartupLocations) {
        self.init(
            policy: policy,
            locations: locations,
            runner: ToolRunner(),
            administrator: PrivilegedRunner(policy: policy, userTrash: userTrash, startup: locations),
            trash: TrashService(policy: policy)
        )
    }

    init(
        policy: RemovalPolicy,
        locations: StartupLocations,
        runner: any ToolRunning,
        administrator: PrivilegedRunner,
        trash: TrashService
    ) {
        self.policy = policy
        self.locations = locations
        launch = LaunchControl(runner: runner)
        self.administrator = administrator
        self.trash = trash
    }

    @concurrent
    public func disable(_ target: StartupTarget, prompt: String) async throws(StartupError) {
        let source = try allowed(target)
        let name = source.lastPathComponent
        let taken = [true, false].contains { exists(locations.parkingFolder(target.folder, wasLoaded: $0).appending(path: name)) }
        guard !taken else { throw .occupied }
        let domain = locations.domain(target.folder)
        var wasLoaded = false
        if let label = target.serviceLabel {
            wasLoaded = await launch.isLoaded(label, domain: domain, from: source)
        }
        let checked = StartupTarget(plist: target.plist, label: target.label, folder: target.folder, wasLoaded: wasLoaded)
        guard !target.folder.needsAdministrator else {
            return try await elevated([.parkStartup(checked)], prompt: prompt)
        }
        let parking = locations.parkingFolder(target.folder, wasLoaded: wasLoaded)
        do {
            try FileManager.default.createDirectory(at: parking, withIntermediateDirectories: true)
        } catch {
            throw .failed(error.localizedDescription)
        }
        if wasLoaded, let label = target.serviceLabel {
            try await launch.bootout(label, domain: domain, from: source)
        }
        do {
            try FileManager.default.moveItem(at: source, to: parking.appending(path: name))
        } catch {
            if wasLoaded {
                try? await launch.bootstrap(source, domain: domain)
            }
            throw .failed(error.localizedDescription)
        }
    }

    @concurrent
    public func enable(_ target: StartupTarget, prompt: String) async throws(StartupError) {
        let parking = locations.parkingFolder(target.folder, wasLoaded: target.wasLoaded)
        guard PrivilegedRunner.isPlist(target.plist, directlyIn: parking) else { throw .invalidItem }
        let destination = locations.folder(target.folder).appending(path: target.plist.lastPathComponent)
        if case .refused(let reason) = policy.verdict(for: destination) {
            throw .refused(reason)
        }
        guard !exists(destination) else { throw .occupied }
        guard !target.folder.needsAdministrator else {
            return try await elevated([.restoreStartup(target)], prompt: prompt)
        }
        do {
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: target.plist, to: destination)
        } catch {
            throw .failed(error.localizedDescription)
        }
        guard target.wasLoaded else { return }
        do {
            try await launch.bootstrap(destination, domain: locations.domain(target.folder))
        } catch {
            try? FileManager.default.moveItem(at: destination, to: target.plist)
            throw error
        }
    }

    @concurrent
    public func moveToTrash(_ target: StartupTarget, prompt: String) async throws(StartupError) {
        let source = try allowed(target)
        let domain = locations.domain(target.folder)
        var loadedLabel: String?
        if let label = target.serviceLabel, await launch.isLoaded(label, domain: domain, from: source) {
            loadedLabel = label
        }
        if target.folder.needsAdministrator {
            let checked = StartupTarget(plist: source, label: target.label, folder: target.folder, wasLoaded: loadedLabel != nil)
            return try await elevated([.trashStartup(checked)], prompt: prompt)
        }
        if let loadedLabel {
            try await launch.bootout(loadedLabel, domain: domain, from: source)
        }
        let report = await trash.moveToTrash([RemovalRequest(url: target.plist, allocatedSize: 0)])
        let outcome = report.entries.first?.outcome
        if outcome != .removed, loadedLabel != nil {
            try? await launch.bootstrap(source, domain: domain)
        }
        switch outcome {
        case .removed: return
        case .refused(let reason): throw .refused(reason)
        case .failed(let message): throw .failed(message)
        default: throw .cancelled
        }
    }

    private func allowed(_ target: StartupTarget) throws(StartupError) -> URL {
        guard PrivilegedRunner.isPlist(target.plist, directlyIn: locations.folder(target.folder)) else { throw .invalidItem }
        switch policy.verdict(for: target.plist) {
        case .refused(let reason): throw .refused(reason)
        case .allowed(let location): return location
        }
    }

    private func elevated(_ commands: [PrivilegedCommand], prompt: String) async throws(StartupError) {
        let results: [PrivilegedResult]
        do {
            results = try await administrator.run(commands, prompt: prompt)
        } catch {
            switch error {
            case .cancelled: throw .cancelled
            case .failed(let message): throw .failed(message)
            }
        }
        for result in results {
            switch result.outcome {
            case .succeeded: continue
            case .refused(let reason): throw .refused(reason)
            case .failed(_, let message): throw .failed(message)
            case .notReported: throw .failed("")
            }
        }
    }

    private func exists(_ url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))) != nil
    }
}
