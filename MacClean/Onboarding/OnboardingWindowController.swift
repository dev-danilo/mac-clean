import AppKit
import SwiftUI

final class OnboardingWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    func showIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: PreferenceKey.onboardingDone) else { return }
        show()
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        UserDefaults.standard.set(true, forKey: PreferenceKey.onboardingDone)
        window?.delegate = nil
        window?.contentViewController = nil
        window = nil
        Task { await MemoryRelief.trim() }
    }

    private func makeWindow() -> NSWindow {
        let content = NSHostingController(
            rootView: OnboardingView { [weak self] in self?.window?.close() }
                .appAppearance()
        )
        let window = NSWindow(contentViewController: content)
        window.styleMask = [.titled, .closable]
        window.title = "MacClean"
        window.isReleasedWhenClosed = false
        window.center()
        window.delegate = self
        return window
    }
}
