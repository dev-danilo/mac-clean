import CleanCore
import SwiftUI

struct CleanupSheet: View {
    let session: CleanupSession
    let actionTitle: LocalizedStringResource

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CleanupPhaseView(session: session, actionTitle: actionTitle, onClose: close)
        .padding(24)
        .frame(width: 460)
        .interactiveDismissDisabled(session.phase == .running)
        .dismissesOnOutsideClick(session.phase != .running, dismiss: close)
    }

    private func close() {
        dismiss()
    }
}

struct CleanupPhaseView: View {
    let session: CleanupSession
    let actionTitle: LocalizedStringResource
    let onClose: () -> Void

    var body: some View {
        VStack {
            switch session.phase {
            case .confirming:
                CleanupConfirmationView(plan: session.plan, actionTitle: actionTitle, onCancel: onClose, onConfirm: session.start)
            case .running:
                CleanupProgressView(progress: session.progress, plan: session.plan, onStop: session.stop)
            case .finished(let result):
                CleanupCompletedView(result: result, onDone: onClose)
            case .failed(let error):
                CleanupFailedView(error: error, onClose: onClose)
            }
        }
    }
}
