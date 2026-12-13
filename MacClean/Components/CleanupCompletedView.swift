import CleanCore
import SwiftUI

struct CleanupCompletedView: View {
    let result: CleanupResult
    let destination: CleanupPlan.Destination
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("Cleanup Complete")
                .font(.title2.bold())
            VStack {
                removedSummary
                    .font(.title3)
                Text("\(result.report.removedCount) items")
                    .foregroundStyle(.secondary)
            }
            .monospacedDigit()
            .accessibilityElement(children: .combine)
            if destination == .trash {
                Text("Space is freed when you empty the Trash.")
                    .foregroundStyle(.secondary)
            }
            ForEach(result.milestones, id: \.self) { milestone in
                Label {
                    Text("You've freed \(Text(bytes: milestone.bytes)) with MacClean.")
                } icon: {
                    Image(systemName: "rosette")
                }
            }
            if !leftBehind.isEmpty {
                DisclosureGroup {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(leftBehind, id: \.request) { entry in
                                VStack(alignment: .leading) {
                                    Text(verbatim: entry.request.url.lastPathComponent)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    if let explanation = entry.outcome.explanation {
                                        Text(explanation)
                                            .font(.callout)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                    .frame(maxHeight: 160)
                } label: {
                    Text("\(leftBehind.count) items were not removed")
                }
            }
            HStack {
                Spacer()
                Button("Done", action: onDone)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .onAppear {
            SoundEffect.completion.play()
        }
    }

    private var removedSummary: Text {
        let size = Text(bytes: result.report.removedBytes)
        return switch destination {
        case .trash: Text("\(size) moved to the Trash")
        case .permanent: Text("\(size) deleted")
        }
    }

    private var leftBehind: [RemovalReport.Entry] {
        result.report.entries.filter { $0.outcome != .removed }
    }
}
