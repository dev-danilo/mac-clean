import CleanCore
import Foundation
import Observation
import Scanners
import SystemTools

enum TuneUpStatus: Equatable {
    case running
    case finished(TuneUpOutcome)
}

@Observable
final class TuneUpModel {
    var selected = Set(TuneUpTask.allCases.filter(\.isSelectedByDefault))
    private(set) var statuses: [TuneUpTask: TuneUpStatus] = [:]
    private(set) var isRunning = false
    var asksSnapshotHold = false
    @ObservationIgnored private var pending: [TuneUpTask] = []

    func run(services: AppServices) {
        if selected.contains(.snapshots) {
            pending = TuneUpTask.allCases.filter(selected.contains)
            asksSnapshotHold = true
        } else {
            start(TuneUpTask.allCases.filter(selected.contains), confirmation: nil, services: services)
        }
    }

    func forget(_ task: TuneUpTask) {
        guard !isRunning else { return }
        statuses[task] = nil
    }

    func retry(_ task: TuneUpTask, services: AppServices) {
        if task == .snapshots {
            pending = [task]
            asksSnapshotHold = true
        } else {
            start([task], confirmation: nil, services: services)
        }
    }

    func confirmSnapshots(_ gesture: DeletionConfirmation.Gesture, services: AppServices) {
        asksSnapshotHold = false
        let confirmation = DeletionConfirmation(items: TuneUpRunner.snapshotConfirmationItems, gesture: gesture)
        start(pending, confirmation: confirmation, services: services)
    }

    private func start(_ tasks: [TuneUpTask], confirmation: DeletionConfirmation?, services: AppServices) {
        guard !isRunning, !tasks.isEmpty, let policy = services.policy else { return }
        isRunning = true
        for task in tasks {
            statuses[task] = nil
        }
        let runner = TuneUpRunner(policy: policy, userTrash: AppServices.userTrash)
        let prompt = String(localized: "MacClean needs your password to run the tune-up.")
        Task {
            await runner.run(
                tasks, confirmation: confirmation, prompt: prompt,
                browserIsOpen: { await Self.anyBrowserIsOpen() },
                started: { await self.set($0, .running) },
                finished: { await self.set($0, .finished($1)) }
            )
            isRunning = false
        }
    }

    private func set(_ task: TuneUpTask, _ status: TuneUpStatus) {
        statuses[task] = status
    }

    private static func anyBrowserIsOpen() -> Bool {
        let apps = OpenApps.current()
        return Browser.allCases.flatMap(\.bundleIdentifiers).contains { apps.app(withBundleIdentifier: $0) != nil }
    }
}
