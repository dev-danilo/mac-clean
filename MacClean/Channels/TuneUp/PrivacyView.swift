import CleanCore
import Scanners
import SwiftUI
import SystemTools

struct PrivacyView: View {
    @Bindable var model: PrivacyModel

    @Environment(AppServices.self) private var services

    var body: some View {
        List {
            ForEach(Browser.allCases.filter { browser in model.items.contains { $0.browser == browser } }, id: \.self) { browser in
                Section {
                    ForEach(model.items.filter { $0.browser == browser }) { item in
                        row(item)
                    }
                } header: {
                    Text(verbatim: browser.displayName)
                }
            }
        }
        .overlay {
            if model.isScanning && model.items.isEmpty {
                ProgressView("Scanning…")
            } else if model.hasScanned && model.items.isEmpty {
                ContentUnavailableView {
                    Label("No Browsing Data Found", systemImage: "hand.raised")
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                VStack(alignment: .leading) {
                    Text("Nothing comes checked. Bookmarks and passwords are never touched.")
                    if model.safariIsUnreadable {
                        Text("Safari needs Full Disk Access.")
                    }
                }
                .foregroundStyle(.secondary)
                Spacer()
                Button("Clean") {
                    model.asksConfirmation = true
                }
                .buttonStyle(.glassProminent)
                .disabled(model.selected.isEmpty || model.isCleaning || services.policy == nil)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
        .sheet(isPresented: $model.asksConfirmation) {
            confirmation
        }
        .sheet(isPresented: $model.showsCompletion) {
            completion
        }
    }

    private var completion: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.largeTitle)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("Cleanup Complete")
                .font(.headline)
            Text(bytes: model.cleanedBytes)
                .font(.title2)
                .monospacedDigit()
            Button("Done") {
                model.showsCompletion = false
            }
            .keyboardShortcut(.defaultAction)
        }
        .padding(24)
        .frame(width: 320)
    }

    private var confirmation: some View {
        VStack(spacing: 16) {
            Text("Clean \(model.chosen.count) items of browsing data?")
                .font(.headline)
            Text(bytes: model.chosenBytes)
                .monospacedDigit()
            Text(model.needsHold
                ? "Files go to the Trash. Firefox history is erased for good."
                : "Files go to the Trash. They are gone for good when you empty it.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if model.needsHold {
                HoldToConfirmButton(title: "Clean") { gesture in
                    model.clean(gesture: gesture, services: services)
                }
            } else {
                Button("Clean") {
                    SoundEffect.click.play()
                    model.clean(gesture: nil, services: services)
                }
                .buttonStyle(.glassProminent)
                .keyboardShortcut(.defaultAction)
            }
            Button("Cancel", role: .cancel) {
                model.asksConfirmation = false
            }
            .keyboardShortcut(.cancelAction)
        }
        .padding(24)
        .frame(width: 380)
    }

    private func row(_ item: PrivacyItem) -> some View {
        HStack {
            Toggle(isOn: selection(item)) {
                VStack(alignment: .leading) {
                    Text(item.kind.title)
                    if !item.profileName.isEmpty {
                        Text(verbatim: item.profileName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .toggleStyle(.checkbox)
            .disabled(model.isCleaning)
            Spacer()
            if let outcome = model.outcomes[item.id], outcome != .cleaned {
                Text(message(outcome))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Text(bytes: item.size)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }

    private func selection(_ item: PrivacyItem) -> Binding<Bool> {
        Binding {
            model.selected.contains(item.id)
        } set: { isOn in
            if isOn {
                model.selected.insert(item.id)
            } else {
                model.selected.remove(item.id)
            }
        }
    }

    private func message(_ outcome: PrivacyOutcome) -> String {
        switch outcome {
        case .cleaned: ""
        case .browserOpen: String(localized: "Skipped: the browser is open.")
        case .needsConfirmation: String(localized: "Not confirmed")
        case .failed(let message): message
        }
    }
}
