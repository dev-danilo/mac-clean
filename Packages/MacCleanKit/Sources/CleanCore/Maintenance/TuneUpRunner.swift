import Foundation
import SystemTools

public enum TuneUpOutcome: Equatable, Sendable {
    case succeeded
    case failed(String)
    case cancelled
    case browserOpen
    case needsConfirmation
}

public struct TuneUpRunner: Sendable {
    public static let snapshotConfirmationItems = [URL(filePath: "/")]

    private let runner: any ToolRunning
    private let administrator: PrivilegedRunner

    public init(policy: RemovalPolicy, userTrash: URL) {
        self.init(runner: ToolRunner(), administrator: PrivilegedRunner(policy: policy, userTrash: userTrash))
    }

    init(runner: any ToolRunning, administrator: PrivilegedRunner) {
        self.runner = runner
        self.administrator = administrator
    }

    @concurrent
    public func run(
        _ tasks: [TuneUpTask],
        confirmation: DeletionConfirmation?,
        prompt: String,
        browserIsOpen: @Sendable () async -> Bool,
        started: @Sendable (TuneUpTask) async -> Void,
        finished: @Sendable (TuneUpTask, TuneUpOutcome) async -> Void
    ) async {
        var privileged: [TuneUpTask] = []
        for task in tasks where task.needsAdministrator {
            if task == .snapshots, !confirmed(confirmation) {
                await finished(task, .needsConfirmation)
            } else {
                privileged.append(task)
            }
        }
        await runPrivileged(privileged, prompt: prompt, started: started, finished: finished)
        for task in tasks where !task.needsAdministrator {
            guard !Task.isCancelled else {
                await finished(task, .cancelled)
                continue
            }
            if task == .fonts, await browserIsOpen() {
                await finished(task, .browserOpen)
                continue
            }
            await started(task)
            await finished(task, await runUser(task))
        }
    }

    private func confirmed(_ confirmation: DeletionConfirmation?) -> Bool {
        guard let confirmation else { return false }
        return (try? confirmation.redeem(for: Self.snapshotConfirmationItems)) != nil
    }

    private func runPrivileged(
        _ tasks: [TuneUpTask],
        prompt: String,
        started: @Sendable (TuneUpTask) async -> Void,
        finished: @Sendable (TuneUpTask, TuneUpOutcome) async -> Void
    ) async {
        guard !tasks.isEmpty else { return }
        for task in tasks {
            await started(task)
        }
        do {
            let results = try await administrator.run(tasks.map { .tuneUp($0) }, prompt: prompt)
            for (task, result) in zip(tasks, results) {
                switch result.outcome {
                case .succeeded: await finished(task, .succeeded)
                case .failed(_, let message): await finished(task, .failed(message))
                case .refused, .notReported: await finished(task, .failed(""))
                }
            }
        } catch {
            let outcome: TuneUpOutcome = switch error {
            case .cancelled: .cancelled
            case .failed(let message): .failed(message)
            }
            for task in tasks {
                await finished(task, outcome)
            }
        }
    }

    private func runUser(_ task: TuneUpTask) async -> TuneUpOutcome {
        for invocation in TuneUpCommand.user(task) {
            do {
                let output = try await runner.run(invocation)
                guard output.succeeded else {
                    let message = output.lastErrorLine
                    return .failed(message.isEmpty ? output.standardOutput.split(whereSeparator: \.isNewline).last.map(String.init) ?? "" : message)
                }
            } catch {
                return error == .cancelled ? .cancelled : .failed(String(describing: error))
            }
        }
        return .succeeded
    }
}
