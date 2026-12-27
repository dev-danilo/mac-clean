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
            if let temperatures = model.sample?.temperatures, temperatures != ComponentTemperatures() {
                Label("Temperature", systemImage: "thermometer.medium")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
                    .accessibilityAddTraits(.isHeader)
                temperature("Chip", systemImage: "cpu", .chip, temperatures.chip)
                temperature("SSD", systemImage: "internaldrive", .storage, temperatures.storage)
                temperature("Battery", systemImage: "battery.100percent", .battery, temperatures.battery)
            }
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
    private func temperature(
        _ title: LocalizedStringKey, systemImage: String, _ component: TemperatureComponent, _ celsius: Double?
    ) -> some View {
        if let celsius {
            let isExpected = component.isExpected(celsius)
            row(title, systemImage: systemImage) {
                HStack {
                    Text(
                        Measurement(value: celsius, unit: UnitTemperature.celsius),
                        format: .measurement(width: .abbreviated, numberFormatStyle: .number.precision(.fractionLength(0)))
                    )
                    Label(
                        isExpected ? "Expected" : "Above expected",
                        systemImage: isExpected ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(isExpected ? .green : .orange)
                }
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
}
