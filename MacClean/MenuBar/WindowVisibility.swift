import AppKit
import SwiftUI

struct WindowVisibility: NSViewRepresentable {
    @Binding var isVisible: Bool

    func makeNSView(context: Context) -> VisibilityView {
        VisibilityView { isVisible = $0 }
    }

    func updateNSView(_ view: VisibilityView, context: Context) {}

    final class VisibilityView: NSView {
        private let report: (Bool) -> Void
        private var observer: (any NSObjectProtocol)?

        init(report: @escaping (Bool) -> Void) {
            self.report = report
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            nil
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let observer {
                NotificationCenter.default.removeObserver(observer)
                self.observer = nil
            }
            guard let window else {
                publish(false)
                return
            }
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.publishOcclusion() }
            }
            publishOcclusion()
        }

        private func publishOcclusion() {
            publish(window?.occlusionState.contains(.visible) ?? false)
        }

        private func publish(_ visible: Bool) {
            Task { report(visible) }
        }
    }
}
