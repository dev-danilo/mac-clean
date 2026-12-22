import Scanners
import SwiftUI

struct DiskCard: View {
    let volume: DiskVolume
    let state: DiskJunkState?
    let isScanning: Bool
    let isEjecting: Bool
    let canClean: Bool
    let onClean: () -> Void
    let onEject: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label {
                    Text(verbatim: volume.name).font(.headline)
                } icon: {
                    Image(systemName: volume.isStartup || volume.isInternal ? "internaldrive" : "externaldrive")
                }
                Spacer()
                Text(verbatim: volume.format)
                    .foregroundStyle(.secondary)
            }
            Gauge(value: Double(usedBytes), in: 0...Double(max(1, volume.totalBytes))) {
                Text("Disk usage")
            }
            .gaugeStyle(.linearCapacity)
            .allowsHitTesting(false)
            .labelsHidden()
            Text("\(Text(bytes: volume.availableBytes)) available of \(Text(bytes: volume.totalBytes))")
                .font(.callout)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            if let note {
                Label {
                    Text(note)
                } icon: {
                    Image(systemName: "eye")
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
            if volume.access == .cleanable {
                junk
                HStack {
                    Spacer()
                    if volume.canEject {
                        Button("Eject", systemImage: "eject", action: onEject)
                            .disabled(isEjecting)
                    }
                    Button("Clean…", systemImage: "trash.slash", action: onClean)
                        .disabled(!canClean || isEjecting || (state?.junk?.items.isEmpty ?? true))
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
    }

    private var usedBytes: UInt64 {
        volume.totalBytes >= volume.availableBytes ? volume.totalBytes - volume.availableBytes : 0
    }

    private var note: LocalizedStringResource? {
        switch volume.access {
        case .startup: "Startup disk. Its junk is handled by the other channels."
        case .timeMachine: "Time Machine disk. View only."
        case .network: "Network disk. View only."
        case .readOnly: "Read-only disk. View only."
        case .cleanable: nil
        }
    }

    @ViewBuilder
    private var junk: some View {
        if isScanning {
            ProgressView("Scanning…")
                .controlSize(.small)
        } else if let found = state?.junk {
            LabeledContent("Disk Trash") {
                Text(bytes: found.bytes(of: .trash))
                    .monospacedDigit()
            }
            LabeledContent("._ and .DS_Store files (\(found.count(of: .metadata)))") {
                Text(bytes: found.bytes(of: .metadata))
                    .monospacedDigit()
            }
            if found.trashNeedsAccess {
                Text("Allow Full Disk Access to MacClean to see the Trash of this disk.")
                    .font(.callout)
                    .foregroundStyle(.orange)
            }
        } else if state?.failed == true {
            Text("This Disk Could Not Be Scanned")
                .foregroundStyle(.orange)
        }
    }
}
