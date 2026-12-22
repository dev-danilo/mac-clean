import AppKit
import SwiftUI

struct DiskMeterView: View {
    let refreshID: Int
    let openDisks: () -> Void

    @State private var volume: BootVolume?

    var body: some View {
        Button(action: openDisks) {
            VStack(alignment: .leading) {
                Label {
                    Text(verbatim: volume?.name ?? "Macintosh HD")
                } icon: {
                    Image(systemName: "internaldrive")
                }
                .font(.headline)
                Gauge(value: Double(volume?.usedBytes ?? 0), in: 0...Double(max(1, volume?.totalBytes ?? 1))) {
                    EmptyView()
                }
                .gaugeStyle(.linearCapacity)
                .allowsHitTesting(false)
                Text("\(Text(bytes: volume?.availableBytes ?? 0)) available of \(Text(bytes: volume?.totalBytes ?? 0))")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding()
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens Disks"))
        .task(id: refreshID) {
            volume = await BootVolume.read()
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification).map({ _ in () }) {
                volume = await BootVolume.read()
            }
        }
    }
}
