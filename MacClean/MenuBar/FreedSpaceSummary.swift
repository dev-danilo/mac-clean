import CleanCore
import SwiftUI

struct FreedSpaceSummary: View {
    let bytes: UInt64

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Space freed")
                .font(.headline)
            Text(bytes: bytes)
                .font(.title2.bold())
                .monospacedDigit()
            if let reached = SpaceMilestone.reached(by: bytes) {
                Label("Milestone reached: \(Int64(reached.bytes), format: .byteCount(style: .file))", systemImage: "trophy")
                    .font(.callout)
            }
            if let next = SpaceMilestone.next(after: bytes) {
                ProgressView(value: Double(bytes), total: Double(next.bytes))
                Text("Next milestone: \(Int64(next.bytes), format: .byteCount(style: .file))")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Text("Every milestone reached.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
