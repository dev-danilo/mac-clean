import SwiftUI

struct DiskUsageBar: View {
    let usage: DiskUsage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    segment(usage.otherBytes, width: proxy.size.width, style: AnyShapeStyle(.secondary))
                    segment(usage.displayedJunk, width: proxy.size.width, style: AnyShapeStyle(.tint))
                    segment(usage.freeBytes, width: proxy.size.width, style: AnyShapeStyle(.quaternary))
                }
                .animation(reduceMotion ? nil : .smooth, value: usage)
            }
            .frame(height: 12)
            HStack(spacing: 16) {
                legend("Used", bytes: usage.otherBytes, style: AnyShapeStyle(.secondary))
                legend("Junk", bytes: usage.displayedJunk, style: AnyShapeStyle(.tint))
                legend("Available", bytes: usage.freeBytes, style: AnyShapeStyle(.quaternary))
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Disk usage"))
        .accessibilityValue(Text("\(Text(bytes: usage.otherBytes)) used, \(Text(bytes: usage.displayedJunk)) junk, \(Text(bytes: usage.freeBytes)) available"))
    }

    private func segment(_ bytes: UInt64, width: CGFloat, style: AnyShapeStyle) -> some View {
        let fraction = usage.totalBytes == 0 ? 0 : Double(bytes) / Double(usage.totalBytes)
        return RoundedRectangle(cornerRadius: 3)
            .fill(style)
            .frame(width: max(0, (width - 4) * fraction))
    }

    private func legend(_ title: LocalizedStringResource, bytes: UInt64, style: AnyShapeStyle) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(style)
                .frame(width: 8, height: 8)
            Text("\(Text(title)) \(Text(bytes: bytes))")
                .monospacedDigit()
        }
    }
}
