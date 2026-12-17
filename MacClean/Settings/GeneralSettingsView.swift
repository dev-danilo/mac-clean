import SwiftUI

struct GeneralSettingsView: View {
    @AppStorage(PreferenceKey.language) private var language = AppLanguage.system
    @AppStorage(PreferenceKey.theme) private var theme = AppTheme.system
    @AppStorage(PreferenceKey.accent) private var accent = AccentChoice.system
    @AppStorage(PreferenceKey.showsMenuBarAgent) private var showsMenuBarAgent = true

    var body: some View {
        Form {
            LaunchAtLoginSection()
            Section {
                Toggle("Show in the menu bar", isOn: $showsMenuBarAgent)
            } footer: {
                Text("Without it, MacClean stays in the Dock while it is running.")
            }
            Section {
                Picker("Language", selection: $language) {
                    ForEach(AppLanguage.allCases) { language in
                        language.title.tag(language)
                    }
                }
            } footer: {
                Text("The window changes language right away. Menus follow after the next launch.")
            }
            Section {
                Picker("Appearance", selection: $theme) {
                    ForEach(AppTheme.allCases) { theme in
                        Text(theme.title).tag(theme)
                    }
                }
                .pickerStyle(.segmented)
                LabeledContent("Accent color") {
                    AccentColorPicker(selection: $accent)
                }
            } footer: {
                Text("The accent color also tints the app icon in the Dock while MacClean is open.")
            }
        }
        .formStyle(.grouped)
        .onChange(of: showsMenuBarAgent) { _, shows in
            guard !shows else { return }
            ActivationPolicy.showInDock()
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
