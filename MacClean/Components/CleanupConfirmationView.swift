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
                Image(systemName: plan.requiresHold ? "trash.slash" : "trash")
                    .foregroundStyle(plan.requiresHold ? .red : Color.accentColor)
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
                if isMixed {
                    GridRow {
                        Text("To the Trash").foregroundStyle(.secondary)
                        HStack {
                            Text("\(plan.trashRequests.count) items")
                            Text(bytes: Self.bytes(of: plan.trashRequests))
                        }
                        .monospacedDigit()
                    }
                    GridRow {
                        Text("Deleted permanently").foregroundStyle(.secondary)
                        HStack {
                            Text("\(plan.deletedRequests.count) items")
                            Text(bytes: Self.bytes(of: plan.deletedRequests))
                        }
                        .monospacedDigit()
                    }
                } else {
                    GridRow {
                        Text("Destination").foregroundStyle(.secondary)
                        Text(plan.trashRequests.isEmpty ? "Deleted permanently" : "Trash")
                    }
                }
            }
            .accessibilityElement(children: .combine)
            Text(note)
                .foregroundStyle(.secondary)
            if !plan.exceptions.isEmpty {
                VStack(alignment: .leading) {
                    ForEach(plan.exceptions.indices, id: \.self) { index in
                        Label {
                            Text(plan.exceptions[index])
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Spacer()
                Button("Cancel", role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                    .controlSize(.large)
                confirmButton
            }
        }
    }

    private var note: LocalizedStringResource {
        plan.trashRequests.isEmpty ? "Deleted for good. It doesn't go to the Trash." : "Goes to the Trash. You review it before emptying the Trash."
    }

    private var isMixed: Bool {
        !plan.trashRequests.isEmpty && !plan.deletedRequests.isEmpty
    }

    private var question: LocalizedStringResource {
        if isMixed {
            return "Clean \(plan.requests.count) items?"
        }
        return plan.requiresHold ? "Delete \(plan.requests.count) items permanently?" : "Move \(plan.requests.count) items to the Trash?"
    }

    @ViewBuilder
    private var confirmButton: some View {
        if plan.requiresHold {
            HoldToConfirmButton(title: actionTitle) { gesture in
                onConfirm(DeletionConfirmation(items: plan.requests.map(\.url), gesture: gesture))
            }
        } else {
            Button {
                SoundEffect.click.play()
                onConfirm(nil)
            } label: {
                Text(actionTitle)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
    }

    private static func bytes(of requests: [RemovalRequest]) -> UInt64 {
        requests.reduce(0) { $0.addingReportingOverflow($1.allocatedSize).overflow ? .max : $0 + $1.allocatedSize }
    }
}
