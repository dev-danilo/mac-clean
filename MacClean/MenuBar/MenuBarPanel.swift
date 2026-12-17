import CleanCore
import SwiftUI

struct MenuBarPanel: View {
    let window: MainWindowController
    let model: MenuBarModel

    @State private var isVisible = false

    var body: some View {
        Group {
            if isVisible {
                content
                    .task { await model.observe(services: window.services) }
            } else {
                Color.clear.frame(height: 1)
                    .onAppear { model.panelClosed(services: window.services) }
            }
        }
        .frame(width: 360)
        .background(WindowVisibility(isVisible: $isVisible))
    }

    @ViewBuilder
    private var content: some View {
        if let session = model.session {
            CleanupPhaseView(session: session, actionTitle: model.cleanup == .trash ? "Empty Trash" : "Clean") {
                if let finished = model.closeCleanup(services: window.services) {
                    window.models?.rescan(after: finished, services: window.services)
                }
            }
            .padding()
            .onChange(of: session.phase) {
                model.refreshTotals(services: window.services)
            }
        } else {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        SystemReadings(model: model)
                        Divider()
                        MemoryHogList(model: model)
                        Divider()
                        FreedSpaceSummary(bytes: model.freedBytes)
                        Divider()
                        ScreenTools(model: model)
                    }
                    .padding()
                }
                .frame(height: 420)
                Divider()
                QuickActions(window: window, model: model)
                    .padding()
            }
        }
    }
}
