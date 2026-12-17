import CleanCore
import SwiftUI

struct AboutSettingsView: View {
    let onboarding: OnboardingWindowController

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("Version") {
                    Text(verbatim: Self.version)
                }
                Button("Review Welcome Tour") {
                    onboarding.show()
                }
            }
            Section("Keyboard shortcuts") {
                ForEach(Channel.allCases) { channel in
                    shortcut(channel.title, keys: channel.shortcut.requiresOption ? "⌥⌘\(channel.shortcut.digit)" : "⌘\(channel.shortcut.digit)")
                }
                shortcut("Settings", keys: "⌘,")
                shortcut("Scan Again", keys: "⌘R")
                shortcut("Protect", keys: "P")
                shortcut("Cancel or close", keys: "Esc")
                LabeledContent("Confirm permanent deletion") {
                    Text("Hold Space or Return")
                }
            }
        }
        .formStyle(.grouped)
        .frame(height: 440)
    }

    private func shortcut(_ name: LocalizedStringResource, keys: String) -> some View {
        LabeledContent {
            Text(verbatim: keys)
        } label: {
            Text(name)
        }
    }
}
