import SwiftUI
import SystemMonitor

struct MonitorGauges: View {
    let sample: MonitorSample?
    let disk: DiskUsage?

    var body: some View {
        HStack(spacing: 24) {
            gauge("CPU", value: sample?.cpu, detail: sample?.cpu.map { Text($0, format: .percent.precision(.fractionLength(0))) })
            gauge(
                "Memory",
                value: sample?.memory.fraction,
                detail: sample.map { Text("\(Text(bytes: $0.memory.usedBytes)) of \(Text(bytes: $0.memory.totalBytes))") }
            )
            gauge(
                "Disk",
                value: disk.map { $0.totalBytes == 0 ? 0 : Double($0.usedBytes) / Double($0.totalBytes) },
                detail: disk.map { Text("\(Text(bytes: $0.usedBytes)) of \(Text(bytes: $0.totalBytes))") }
            )
        }
    }

    private func gauge(_ title: LocalizedStringResource, value: Double?, detail: Text?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            Gauge(value: value ?? 0, in: 0...1) {
                EmptyView()
            }
            .gaugeStyle(.linearCapacity)
            .allowsHitTesting(false)
            (detail ?? Text(verbatim: "—"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
