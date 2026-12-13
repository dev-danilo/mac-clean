import AppKit
import SwiftUI

struct MenuBarPanel: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading) {
            Button("Open MacClean", action: openMainWindow)
            Divider()
            Button("Quit MacClean", action: quit)
                .keyboardShortcut("q")
        }
        .buttonStyle(.borderless)
        .padding()
        .frame(width: 240, alignment: .leading)
    }

    private func openMainWindow() {
        ActivationPolicy.showInDock()
        openWindow(id: WindowID.main)
        NSApp.activate()
    }

    private func quit() {
        NSApp.terminate(nil)
    }
}
