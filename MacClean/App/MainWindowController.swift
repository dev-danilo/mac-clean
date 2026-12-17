import AppKit
import CleanCore
import Observation
import SwiftUI

@Observable
final class MainWindowController: NSObject, NSWindowDelegate {
    private static let frameName = "main"
    private static let defaultSize = NSSize(width: 980, height: 640)

    let services = AppServices()
    private(set) var isOpen = false
    private(set) var models: ChannelModels?
    @ObservationIgnored private var window: NSWindow?
    @ObservationIgnored private var needsReload = false

    func show() {
        reloadIfIdle()
        ActivationPolicy.showInDock()
        let window = window ?? makeWindow()
        self.window = window
        isOpen = true
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func show(_ destination: SidebarDestination) {
        let wasOpen = models != nil
        show()
        guard let models else { return }
        models.selection = destination
        if wasOpen, destination == .channel(.home), models.home.hasScanned, !models.isBusy {
            models.home.scan(services: services)
        }
    }

    func reloadResults() {
        needsReload = models != nil
        reloadIfIdle()
    }

    func reloadIfIdle() {
        guard needsReload, let models, !models.isBusy, !models.isScanning else { return }
        needsReload = false
        self.models = window == nil ? nil : ChannelModels()
    }

    func windowWillClose(_ notification: Notification) {
        window?.delegate = nil
        window?.contentViewController = nil
        window = nil
        isOpen = false
        if let models, models.isBusy {
            models.spaceLens.scheduleRelease()
            models.release(models.selection)
        } else {
            models = nil
            needsReload = false
        }
        ActivationPolicy.hideFromDockIfAgentShown()
        Task { await MemoryRelief.trim() }
    }

    private func makeWindow() -> NSWindow {
        models = models ?? ChannelModels()
        let content = NSHostingController(
            rootView: MainContent(controller: self)
                .environment(services)
                .appAppearance()
        )
        content.sceneBridgingOptions = [.toolbars, .title]
        content.sizingOptions = [.minSize]
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.defaultSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .unified
        window.contentViewController = content
        window.setContentSize(Self.defaultSize)
        window.center()
        window.setFrameUsingName(Self.frameName)
        window.setFrameAutosaveName(Self.frameName)
        window.delegate = self
        return window
    }
}

private struct MainContent: View {
    let controller: MainWindowController

    var body: some View {
        if let models = controller.models {
            RootView(models: models)
                .id(ObjectIdentifier(models))
                .onChange(of: models.isBusy || models.isScanning, initial: true) {
                    controller.reloadIfIdle()
                }
        }
    }
}
