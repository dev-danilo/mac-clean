import Scanners
import SwiftUI

struct AppFootprintRow: View {
    let footprint: AppFootprint

    var body: some View {
        HStack {
            AppIcon(url: footprint.app.url, size: 24)
            VStack(alignment: .leading) {
                Text(verbatim: footprint.app.name)
                    .lineLimit(1)
                if let version = footprint.app.version {
                    Text("Version \(version)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(bytes: footprint.totalSize)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
