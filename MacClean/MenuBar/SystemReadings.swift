import SwiftUI
import SystemMonitor

struct SystemReadings: View {
    let model: MenuBarModel

    var body: some View {
        VStack(spacing: 6) {
            row("CPU", systemImage: "cpu") {
                HStack {
                    percent(model.sample?.cpu)
                    Text("\(ProcessInfo.processInfo.activeProcessorCount) cores")
                        .foregroundStyle(.secondary)
                }
            }
            row("Memory", systemImage: "memorychip") {
                HStack {
                    percent(model.sample?.memory.fraction)
                    if let memory = model.sample?.memory {
                        Text(bytes: memory.usedBytes)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            row("Disk", systemImage: "internaldrive") {
                if let volume = model.volume {
                    Text("\(volume.availableBytes, format: .byteCount(style: .file)) free")
                } else {
                    Text(verbatim: "—")
                }
            }
            row("Network", systemImage: "network") {
                if let network = model.sample?.network {
                    HStack {
                        speed(network.receivedPerSecond, systemImage: "arrow.down", label: "Download")
                        speed(network.sentPerSecond, systemImage: "arrow.up", label: "Upload")
                    }
                } else {
                    Text(verbatim: "—")
                }
            }
            if let battery = model.sample?.battery {
                row("Battery", systemImage: battery.isCharging ? "battery.100percent.bolt" : "battery.100percent") {
                    HStack {
                        percent(battery.level)
                        if battery.isCharging {
                            Text("Charging")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            row("GPU", systemImage: "cube") {
                percent(model.sample?.gpu)
            }
            row("Thermal state", systemImage: "thermometer.medium") {
                Text(thermalTitle)
            }
            temperature("Chip temperature", systemImage: "cpu", model.sample?.temperatures.chip)
            temperature("SSD temperature", systemImage: "internaldrive", model.sample?.temperatures.storage)
            temperature("Battery temperature", systemImage: "battery.100percent", model.sample?.temperatures.battery)
        }
        .monospacedDigit()
    }

    private func row(_ title: LocalizedStringKey, systemImage: String, @ViewBuilder value: () -> some View) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
            Spacer()
            value()
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func temperature(_ title: LocalizedStringKey, systemImage: String, _ celsius: Double?) -> some View {
        if let celsius {
            row(title, systemImage: systemImage) {
                Text(
                    Measurement(value: celsius, unit: UnitTemperature.celsius),
                    format: .measurement(width: .abbreviated, numberFormatStyle: .number.precision(.fractionLength(0)))
                )
            }
        }
    }

    private func percent(_ fraction: Double?) -> Text {
        guard let fraction else { return Text(verbatim: "—") }
        return Text(fraction, format: .percent.precision(.fractionLength(0)))
    }

    private func speed(_ bytesPerSecond: Double, systemImage: String, label: LocalizedStringKey) -> some View {
        Label {
            Text("\(Int64(bytesPerSecond), format: .byteCount(style: .file))/s")
        } icon: {
            Image(systemName: systemImage)
                .accessibilityLabel(label)
        }
        .labelStyle(.titleAndIcon)
    }

    private var thermalTitle: LocalizedStringKey {
        switch model.sample?.thermal {
        case .nominal: "Normal"
        case .fair: "Fair"
        case .serious: "Serious"
        case .critical: "Critical"
        default: "—"
        }
    }
}
