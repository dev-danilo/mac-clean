import SwiftUI

struct TuneUpChannelView: View {
    enum Tab {
        case tuneUp
        case privacy
    }

    let tuneUp: TuneUpModel
    let privacy: PrivacyModel

    @Environment(AppServices.self) private var services
    @State private var tab = Tab.tuneUp

    var body: some View {
        Group {
            switch tab {
            case .tuneUp:
                TuneUpView(model: tuneUp)
            case .privacy:
                PrivacyView(model: privacy)
                    .onAppear { privacy.scanIfNeeded(services: services) }
            }
        }
        .windowTitle("Mac Tune-Up", subtitle: nil)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("View", selection: $tab) {
                    Text("Tune-Up").tag(Tab.tuneUp)
                    Text("Privacy").tag(Tab.privacy)
                }
                .pickerStyle(.segmented)
            }
            if tab == .privacy {
                ToolbarItem {
                    Button("Scan Again", systemImage: "arrow.clockwise") {
                        privacy.scan(services: services)
                    }
                    .keyboardShortcut("r")
                    .disabled(privacy.isScanning)
                }
            }
        }
    }
}
