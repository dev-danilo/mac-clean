import AppKit
import SwiftUI

private final class CleanerWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

final class ScreenCleaner {
    private static let escapeKey: UInt16 = 53
    private static let exitHold = Duration.seconds(3)

    private var windows: [NSWindow] = []
    private var keyMonitor: Any?
    private var observers: [any NSObjectProtocol] = []
    private var exit: Task<Void, Never>?

    func show(_ color: NSColor, hint: LocalizedStringResource) {
        close()
        NSApp.activate()
        windows = NSScreen.screens.map { screen in
            let window = CleanerWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.backgroundColor = color
            window.contentView = NSHostingView(rootView: ScreenCleanerHint(hint: hint, isDark: color == .black) { [weak self] in self?.close() })
            window.setFrame(screen.frame, display: true)
            window.makeKeyAndOrderFront(nil)
            return window
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            guard let self else { return event }
            handle(event)
            return nil
        }
        observers = [NSApplication.didResignActiveNotification, NSApplication.didChangeScreenParametersNotification].map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            }
        }
    }

    func close() {
        exit?.cancel()
        exit = nil
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        windows.forEach { $0.close() }
        windows = []
    }

    private func handle(_ event: NSEvent) {
        guard event.keyCode == Self.escapeKey else { return }
        if event.type == .keyUp {
            exit?.cancel()
            exit = nil
        } else if exit == nil {
            exit = Task {
                try? await Task.sleep(for: Self.exitHold)
                guard !Task.isCancelled else { return }
                close()
            }
        }
    }
}

private struct ScreenCleanerHint: View {
    let hint: LocalizedStringResource
    let isDark: Bool
    let onLongPress: () -> Void

    @State private var isShown = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(hint)
            .font(.title2)
            .foregroundStyle(isDark ? .white : .black)
            .opacity(isShown ? 0.7 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
            .onLongPressGesture(minimumDuration: 3, perform: onLongPress)
            .task {
                try? await Task.sleep(for: .seconds(4))
                withAnimation(reduceMotion ? nil : .easeOut) {
                    isShown = false
                }
            }
    }
}
