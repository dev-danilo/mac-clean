import AppKit
import CleanCore
import Scanners
import SwiftUI
import SystemTools

struct DisksChannelView: View {
    @Bindable var model: DisksModel

    @Environment(AppServices.self) private var services
    @Environment(ChannelFindings.self) private var findings

    var body: some View {
        List(model.volumes) { volume in
            DiskCard(
                volume: volume,
                state: model.states[volume.id],
                isScanning: model.isScanning(volume),
                isEjecting: model.ejecting.contains(volume.id),
                canClean: services.cleanup != nil,
                onClean: { model.startCleanup(of: volume, with: services.cleanup) },
                onEject: { Task { await model.eject(volume) } }
            )
        }
        .windowTitle("Disks", subtitle: nil)
        .toolbar {
            ToolbarItem {
                Button("Scan Again", systemImage: "arrow.clockwise") {
                    model.rescan()
                }
                .keyboardShortcut("r")
            }
        }
        .sheet(item: $model.session) { session in
            CleanupSheet(session: session, actionTitle: "Clean")
        }
        .alert("The Disk Is in Use", isPresented: isBlocked, presenting: model.blocked) { disk in
            if model.canQuit(disk) {
                Button("Quit and Eject") {
                    Task { await model.quitAndEject(disk) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { disk in
            Text("“\(disk.volume.name)” is being used by \(disk.names). Close it to eject the disk.")
        }
        .alert("The Disk Could Not Be Ejected", isPresented: $model.showsError) {
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
        .onChange(of: model.session?.phase) { _, phase in
            switch phase {
            case .finished, .failed: model.finishCleanup()
            default: break
            }
        }
        .onChange(of: model.foundBytes, initial: true) { _, total in
            findings.set(total, for: .channel(.disks))
        }
        .task {
            model.policy = services.policy
            model.refresh()
        }
        .task { await refresh(on: NSWorkspace.didMountNotification) }
        .task { await refresh(on: NSWorkspace.didUnmountNotification) }
        .task { await refresh(on: NSWorkspace.didRenameVolumeNotification) }
    }

    private func refresh(on name: Notification.Name) async {
        for await _ in NSWorkspace.shared.notificationCenter.notifications(named: name).map({ _ in () }) {
            model.refresh()
        }
    }

    private var isBlocked: Binding<Bool> {
        Binding {
            model.blocked != nil
        } set: { shown in
            if !shown {
                model.blocked = nil
            }
        }
    }
}
