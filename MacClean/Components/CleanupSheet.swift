import CleanCore
import SwiftUI

struct CleanupSheet: View {
    let session: CleanupSession
    let actionTitle: LocalizedStringResource

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack {
            switch session.phase {
            case .confirming:
                CleanupConfirmationView(plan: session.plan, actionTitle: actionTitle, onCancel: close, onConfirm: session.start)
            case .running:
                CleanupProgressView(progress: session.progress, destination: session.plan.destination, onStop: session.stop)
            case .finished(let result):
                CleanupCompletedView(result: result, destination: session.plan.destination, onDone: close)
            case .failed(let error):
                CleanupFailedView(error: error, onClose: close)
            }
        }
        .padding(24)
        .frame(width: 460)
        .interactiveDismissDisabled(session.phase == .running)
        .dismissesOnOutsideClick(session.phase != .running, dismiss: close)
    }

    private func close() {
        dismiss()
    }
}
