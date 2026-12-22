import SwiftUI
import SystemTools

struct ScreenTools: View {
    let model: MenuBarModel

    @Environment(\.locale) private var locale
    @State private var choosesDuration = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Keep screen awake", systemImage: "cup.and.saucer")
                Spacer()
                if model.keepAwake.isActive {
                    if let endsAt = model.keepAwake.endsAt {
                        Text("Until \(endsAt, format: .dateTime.hour().minute())")
                            .foregroundStyle(.secondary)
                    }
                    Button("Turn Off") {
                        model.keepAwake.stop()
                    }
                } else {
                    Button("Turn On") {
                        choosesDuration.toggle()
                    }
                }
            }
            if choosesDuration && !model.keepAwake.isActive {
                HStack {
                    Spacer()
                    Button("15 minutes") { keepAwake(for: .seconds(15 * 60)) }
                    Button("1 hour") { keepAwake(for: .seconds(60 * 60)) }
                    Button("4 hours") { keepAwake(for: .seconds(4 * 60 * 60)) }
                    Button("Until turned off") { keepAwake(for: nil) }
                }
                .controlSize(.small)
            }
            HStack {
                Label("Clean the screen", systemImage: "display")
                Spacer()
                Button("Black") { showCleaner(.black) }
                Button("White") { showCleaner(.white) }
            }
        }
    }

    private func keepAwake(for duration: Duration?) {
        choosesDuration = false
        model.keepAwake.start(for: duration)
    }

    private func showCleaner(_ color: NSColor) {
        var hint: LocalizedStringResource = "Hold Esc for 3 seconds to exit."
        hint.locale = locale
        model.screenCleaner.show(color, hint: hint)
    }
}
