import CleanCore
import SwiftUI

struct SelectionInspector: View {
    let summary: SelectionSummary
    let foundBytes: UInt64
    let destination: CleanupPlan.Destination
    let actionTitle: LocalizedStringResource
    let unavailableReason: String?
    let action: () -> Void

    var body: some View {
        Form {
            Section("Selected") {
                VStack(alignment: .leading) {
                    Text(bytes: summary.bytes)
                        .font(.largeTitle.bold())
                        .fontDesign(.rounded)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("\(summary.count) items")
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                Gauge(value: Double(summary.bytes), in: 0...Double(max(1, foundBytes))) {
                    Text("Selected")
                } currentValueLabel: {
                    Text(bytes: summary.bytes)
                } minimumValueLabel: {
                    Text(bytes: UInt64(0))
                } maximumValueLabel: {
                    Text(bytes: foundBytes)
                }
                .gaugeStyle(.linearCapacity)
                .allowsHitTesting(false)
                LabeledContent("Destination") {
                    Text(destination.title)
                }
                Text(destination.note)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            if let unavailableReason {
                Section {
                    Label(unavailableReason, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            }
        }
        .formStyle(.grouped)
        .safeAreaInset(edge: .bottom) {
            Button {
                SoundEffect.click.play()
                action()
            } label: {
                Text(actionTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.extraLarge)
            .disabled(summary.count == 0 || unavailableReason != nil)
            .padding()
        }
    }
}
