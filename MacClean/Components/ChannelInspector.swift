import AppKit
import SwiftUI

nonisolated enum WindowLayout {
    static let compactWidth: CGFloat = 900
}

struct ChannelInspector<Inspector: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder let inspector: () -> Inspector

    @Environment(\.isCompactWindow) private var isCompactWindow

    func body(content: Content) -> some View {
        content.inspector(isPresented: visibility) {
            inspector()
                .inspectorColumnWidth(min: 240, ideal: 280, max: 360)
        }
    }

    private var visibility: Binding<Bool> {
        Binding {
            isPresented && !isCompactWindow
        } set: { shown in
            let width = (NSApp.mainWindow ?? NSApp.keyWindow)?.frame.width ?? .infinity
            if shown || width >= WindowLayout.compactWidth {
                isPresented = shown
            }
        }
    }
}

extension EnvironmentValues {
    @Entry var isCompactWindow = false
}

extension View {
    func channelInspector<Inspector: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder inspector: @escaping () -> Inspector
    ) -> some View {
        modifier(ChannelInspector(isPresented: isPresented, inspector: inspector))
    }
}
