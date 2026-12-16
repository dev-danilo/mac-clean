import CleanCore
import SwiftUI
import SystemTools

struct TuneUpView: View {
    @Bindable var model: TuneUpModel

    @Environment(AppServices.self) private var services

    var body: some View {
        List(TuneUpTask.allCases) { task in
            row(task)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Text("macOS asks for the password only once per run.")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Run Tune-Up") {
                    SoundEffect.click.play()
                    model.run(services: services)
                }
                .buttonStyle(.glassProminent)
                .disabled(model.isRunning || model.selected.isEmpty || services.policy == nil)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
        .sheet(isPresented: $model.asksSnapshotHold) {
            VStack(spacing: 16) {
                Text("Delete local Time Machine snapshots?")
                    .font(.headline)
                Text("Frees purgeable space. Can't be undone. The backup disk is not touched.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                HoldToConfirmButton(title: "Run Tune-Up") { gesture in
                    model.confirmSnapshots(gesture, services: services)
                }
                Button("Cancel", role: .cancel) {
                    model.asksSnapshotHold = false
                }
                .keyboardShortcut(.cancelAction)
            }
            .padding(24)
            .frame(width: 380)
        }
    }

    private func row(_ task: TuneUpTask) -> some View {
        HStack {
            Toggle(isOn: selection(task)) {
                VStack(alignment: .leading) {
                    Text(task.title)
                    HStack {
                        Text(task.duration)
                        if task.needsAdministrator {
                            Label("Password", systemImage: "lock")
                        }
                        if let note = task.note {
                            Text(note)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.checkbox)
            .disabled(model.isRunning)
            Spacer()
            status(task)
        }
    }

    @ViewBuilder
    private func status(_ task: TuneUpTask) -> some View {
        switch model.statuses[task] {
        case nil:
            EmptyView()
        case .running:
            ProgressView()
                .controlSize(.small)
        case .finished(.succeeded):
            Label("Done", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .finished(let outcome):
            VStack(alignment: .trailing) {
                Text(message(outcome))
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
                if task == .disk, case .failed = outcome {
                    Text("Use First Aid in Disk Utility.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button("Run Again") {
                    model.retry(task, services: services)
                }
                .disabled(model.isRunning)
            }
        }
    }

    private func selection(_ task: TuneUpTask) -> Binding<Bool> {
        Binding {
            model.selected.contains(task)
        } set: { isOn in
            if isOn {
                model.selected.insert(task)
            } else {
                model.selected.remove(task)
            }
        }
    }

    private func message(_ outcome: TuneUpOutcome) -> String {
        switch outcome {
        case .succeeded: ""
        case .cancelled: String(localized: "Cancelled")
        case .browserOpen: String(localized: "Close your browsers first. They hold the fonts open.")
        case .needsConfirmation: String(localized: "Not confirmed")
        case .failed(let message): message.isEmpty ? String(localized: "Failed") : message
        }
    }
}
