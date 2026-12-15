import CleanCore
import SwiftUI

struct CleanupCompletedView: View {
    private enum Outcome {
        case complete
        case partial
        case nothing

        var title: LocalizedStringResource {
            switch self {
            case .complete: "Cleanup Complete"
            case .partial: "Cleanup Partly Complete"
            case .nothing: "Nothing Was Removed"
            }
        }

        var symbolName: String {
            switch self {
            case .complete: "checkmark.circle.fill"
            case .partial: "exclamationmark.triangle.fill"
            case .nothing: "xmark.circle.fill"
            }
        }

        var color: Color {
            switch self {
            case .complete: .green
            case .partial: .orange
            case .nothing: .red
            }
        }
    }

    let result: CleanupResult
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: outcome.symbolName)
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(outcome.color)
                .accessibilityHidden(true)
            Text(outcome.title)
                .font(.title2.bold())
            VStack {
                if result.trashedBytes > 0 || result.deletedBytes == 0 {
                    Text("\(Text(bytes: result.trashedBytes)) moved to the Trash")
                        .font(.title3)
                }
                if result.deletedBytes > 0 {
                    Text("\(Text(bytes: result.deletedBytes)) deleted")
                        .font(.title3)
                }
                Text("\(result.report.removedCount) items")
                    .foregroundStyle(.secondary)
            }
            .monospacedDigit()
            .accessibilityElement(children: .combine)
            if result.trashedBytes > 0 {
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
            if outcome == .complete {
                SoundEffect.completion.play()
            }
        }
    }

    private var outcome: Outcome {
        if result.report.removedCount == 0 {
            return .nothing
        }
        return leftBehind.isEmpty ? .complete : .partial
    }

    private var leftBehind: [RemovalReport.Entry] {
        result.report.entries.filter { $0.outcome != .removed }
    }
}
