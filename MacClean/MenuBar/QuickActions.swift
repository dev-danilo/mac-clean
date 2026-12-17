import CleanCore
import SwiftUI
import SystemTools

struct QuickActions: View {
    let window: MainWindowController
    let model: MenuBarModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let message {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button("Clean Junk", systemImage: "sparkles") {
                    model.cleanJunk(services: window.services)
                }
                Button("Empty Trash", systemImage: "trash") {
                    model.emptyTrash(services: window.services)
                }
                if model.scanning != nil {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel(Text("Scanning…"))
                }
            }
            .disabled(model.scanning != nil)
            Button("Free Inactive Memory", systemImage: "memorychip") {
                model.freeMemory(services: window.services)
            }
            .disabled(model.tuneUp.isRunning)
            Divider()
            HStack {
                Button("Open MacClean") {
                    dismiss()
                    window.show()
                }
                Spacer()
                Button("Quit MacClean") {
                    NSApp.terminate(nil)
                }
                .keyboardShortcut("q")
            }
        }
    }

    private var message: LocalizedStringKey? {
        switch model.tuneUp.statuses[.memory] {
        case .running: return "Freeing inactive memory…"
        case .finished(.succeeded): return "Inactive memory freed."
        case .finished(.cancelled): return "Canceled."
        case .finished: return "Inactive memory could not be freed."
        case nil: break
        }
        return switch model.notice {
        case .noJunk: "No junk found."
        case .emptyTrash: "The Trash is empty."
        case .trashNeedsFullDiskAccess: "Full Disk Access is needed to read the Trash."
        case .trashUnreadable: "The Trash could not be read."
        case .unavailable: "Cleaning is unavailable. Open MacClean for details."
        case nil: nil
        }
    }
}
