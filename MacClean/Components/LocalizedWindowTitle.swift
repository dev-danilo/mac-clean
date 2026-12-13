import SwiftUI

struct LocalizedWindowTitle: ViewModifier {
    let title: LocalizedStringResource
    let subtitle: LocalizedStringResource?

    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        content
            .navigationTitle(title.resolved(in: locale))
            .navigationSubtitle(subtitle?.resolved(in: locale) ?? "")
    }
}

extension View {
    func windowTitle(_ title: LocalizedStringResource, subtitle: LocalizedStringResource? = nil) -> some View {
        modifier(LocalizedWindowTitle(title: title, subtitle: subtitle))
    }
}
