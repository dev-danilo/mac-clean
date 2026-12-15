import CleanCore
import SwiftUI

struct CleanupProgressView: View {
    let progress: RemovalProgress?
    let plan: CleanupPlan
    let onStop: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title3.bold())
            ProgressView(value: progress?.fraction ?? 0)
            if let progress {
                Text("\(progress.completed + 1) of \(progress.total)")
                    .monospacedDigit()
                Text(verbatim: progress.current.url.lastPathComponent)
                    .bold()
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(verbatim: progress.current.url.deletingLastPathComponent().path(percentEncoded: false))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            HStack {
                Spacer()
                Button("Stop", action: onStop)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var title: LocalizedStringResource {
        if plan.deletedRequests.isEmpty {
            return "Moving to the Trash…"
        }
        return plan.trashRequests.isEmpty ? "Deleting…" : "Cleaning…"
    }
}
