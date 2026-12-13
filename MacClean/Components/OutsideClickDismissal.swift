import AppKit
import SwiftUI

struct OutsideClickDismissal: ViewModifier {
    let isEnabled: Bool
    let dismiss: () -> Void

    @State private var monitor: Any?

    func body(content: Content) -> some View {
        content
            .onChange(of: isEnabled, initial: true) { _, isEnabled in
                isEnabled ? install() : remove()
            }
            .onDisappear(perform: remove)
    }

    private func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
            guard let window = event.window, window.attachedSheet != nil, window.sheetParent == nil else { return event }
            dismiss()
            return nil
        }
    }

    private func remove() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
    }
}

extension View {
    func dismissesOnOutsideClick(_ isEnabled: Bool, dismiss: @escaping () -> Void) -> some View {
        modifier(OutsideClickDismissal(isEnabled: isEnabled, dismiss: dismiss))
    }
}
