import CleanCore
import SwiftUI

struct CleanupConfirmationView: View {
    let plan: CleanupPlan
    let actionTitle: LocalizedStringResource
    let onCancel: () -> Void
    let onConfirm: (DeletionConfirmation?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label {
                Text(question)
                    .font(.title3.bold())
            } icon: {
                Image(systemName: plan.destination == .trash ? "trash" : "trash.slash")
                    .foregroundStyle(plan.destination == .trash ? Color.accentColor : .red)
            }
            Grid(alignment: .leading, verticalSpacing: 6) {
                GridRow {
                    Text("Items").foregroundStyle(.secondary)
                    Text(plan.requests.count, format: .number).monospacedDigit()
                }
                GridRow {
                    Text("Size").foregroundStyle(.secondary)
                    Text(bytes: plan.totalBytes).monospacedDigit()
                }
                GridRow {
                    Text("Destination").foregroundStyle(.secondary)
                    Text(plan.destination.title)
                }
            }
            .accessibilityElement(children: .combine)
            Text(plan.destination.note)
                .foregroundStyle(.secondary)
            if !plan.exceptions.isEmpty {
                VStack(alignment: .leading) {
                    ForEach(plan.exceptions.indices, id: \.self) { index in
                        Label {
                            Text(plan.exceptions[index])
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                confirmButton
            }
        }
    }

    private var question: LocalizedStringResource {
        switch plan.destination {
        case .trash: "Move \(plan.requests.count) items to the Trash?"
        case .permanent: "Delete \(plan.requests.count) items permanently?"
        }
    }

    @ContentBuilder
    private var confirmButton: some View {
        switch plan.destination {
        case .trash:
            Button {
                SoundEffect.click.play()
                onConfirm(nil)
            } label: {
                Text(actionTitle)
            }
            .buttonStyle(.glassProminent)
            .keyboardShortcut(.defaultAction)
        case .permanent:
            HoldToConfirmButton(title: actionTitle) { gesture in
                onConfirm(DeletionConfirmation(items: plan.requests.map(\.url), gesture: gesture))
            }
        }
    }
}
