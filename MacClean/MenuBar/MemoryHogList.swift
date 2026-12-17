import SwiftUI

struct MemoryHogList: View {
    let model: MenuBarModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Eating memory")
                .font(.headline)
            ForEach(model.apps) { app in
                HStack {
                    if let icon = app.icon {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 20, height: 20)
                            .accessibilityHidden(true)
                    }
                    Text(verbatim: app.name)
                        .lineLimit(1)
                    Spacer()
                    Text(bytes: app.bytes)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Button("Quit") {
                        model.quit(app)
                    }
                    .controlSize(.small)
                    .accessibilityLabel(Text("Quit \(app.name)"))
                }
            }
        }
        .onHover { model.holdsAppOrder = $0 }
    }
}
