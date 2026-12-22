import AppKit
import Scanners
import SwiftUI

struct UpdaterChannelView: View {
    @Bindable var model: UpdaterModel

    @Environment(AppServices.self) private var services

    var body: some View {
        List(model.updates) { update in
            UpdateRow(update: update, status: model.statuses[update.id]) {
                model.update(update, services: services)
            } onQuitAndUpdate: {
                model.quitAndUpdate(update, services: services)
            }
            .contextMenu {
                Button("Ignore This Version") {
                    model.ignore(update)
                }
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([update.app])
                }
            }
        }
        .overlay {
            if model.isChecking {
                ProgressView("Checking for updates…")
            } else if model.hasChecked && model.updates.isEmpty {
                ContentUnavailableView {
                    Label("No Updates Found", systemImage: "checkmark.circle")
                }
            }
        }
        .windowTitle("App Updater", subtitle: model.isChecking ? "Checking for updates…" : nil)
        .toolbar {
            ToolbarItem {
                Button("Scan Again", systemImage: "arrow.clockwise") {
                    model.check()
                }
                .keyboardShortcut("r")
                .disabled(model.isChecking || model.isBusy)
            }
            ToolbarItem {
                Button("Update All") {
                    SoundEffect.click.play()
                    model.updateAll(services: services)
                }
                .disabled(model.installable.isEmpty || model.isBusy || model.isChecking)
            }
        }
        .alert("The List Could Not Be Updated", isPresented: $model.showsError) {
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
        .onAppear {
            model.checkIfNeeded()
        }
    }
}
