import SwiftUI

struct AppAppearance: ViewModifier {
    @AppStorage(PreferenceKey.language) private var language = AppLanguage.system
    @AppStorage(PreferenceKey.theme) private var theme = AppTheme.system
    @AppStorage(PreferenceKey.accent) private var accent = AccentChoice.system

    func body(content: Content) -> some View {
        content
            .environment(\.locale, language.locale)
            .tint(accent.color)
            .onChange(of: language, initial: true) { _, language in
                language.applyToNextLaunch()
            }
            .onChange(of: theme, initial: true) { _, theme in
                theme.apply()
            }
            .onChange(of: accent, initial: true) { _, accent in
                DockIcon.apply(accent)
            }
    }
}

extension View {
    func appAppearance() -> some View {
        modifier(AppAppearance())
    }
}
